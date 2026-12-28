package com.leshy.app

import android.app.Application
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

class Leshy : Application() {
    val home by lazy { Home(this) }
}

val Context.home get() = (applicationContext as Leshy).home

class Staying : Service() {
    private val scope = MainScope()

    override fun onCreate() {
        super.onCreate()
        scope.launch(Dispatchers.Main) { home.watch() }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ServiceCompat.startForeground(this, STAYING, home.notices.staying(), ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        return START_STICKY
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?) = null
}

fun Context.stayConnected() {
    val staying = Intent(this, Staying::class.java)
    if (home.machines.isNotEmpty() && home.notices.allowed) ContextCompat.startForegroundService(this, staying) else stopService(staying)
}

class Started : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action in listOf(Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED)) context.stayConnected()
    }
}
