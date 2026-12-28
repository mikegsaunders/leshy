package com.leshy.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.core.app.NotificationCompat

private const val WANTED = "wanted"
private const val CONNECTED = "connected"
private const val AGENT = 2
private const val MACHINE_ID = "machine"
private const val AGENT_ID = "agent"
const val STAYING = 1

class Notices(private val context: Context) {
    private val manager = context.getSystemService(NotificationManager::class.java)

    init {
        manager.createNotificationChannels(
            listOf(
                NotificationChannel(WANTED, "An agent wants you", NotificationManager.IMPORTANCE_HIGH),
                NotificationChannel(CONNECTED, "Staying connected", NotificationManager.IMPORTANCE_MIN).apply { setShowBadge(false) },
            ),
        )
    }

    val allowed get() = manager.areNotificationsEnabled()

    fun post(row: Row) {
        val text = row.agent.command?.let { "wants to run $it" } ?: row.wants().text
        val notice = begin(WANTED, opening(row.place)).setContentTitle(row.agent.name).setContentText(text).setSubText(row.machine)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text)).setAutoCancel(true).setOnlyAlertOnce(true).build()
        manager.notify(row.place.tag, AGENT, notice)
    }

    fun clear(place: Place) = manager.cancel(place.tag, AGENT)

    fun staying(): Notification = begin(CONNECTED, opening(null)).setContentTitle("connected to your agents").setOngoing(true).build()

    private fun begin(channel: String, tap: PendingIntent) =
        NotificationCompat.Builder(context, channel).setSmallIcon(R.drawable.notice).setColor(context.getColor(R.color.alert)).setContentIntent(tap)

    private fun opening(place: Place?): PendingIntent {
        val intent = Intent(context, MainActivity::class.java)
        if (place != null) {
            intent.setData(Uri.fromParts("leshy", place.tag, null)).putExtra(MACHINE_ID, place.machine).putExtra(AGENT_ID, place.agent)
        }
        return PendingIntent.getActivity(context, 0, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    }
}

private val Place.tag get() = "$machine/$agent"

fun Intent.place(): Place? {
    if (flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
    return Place(getStringExtra(MACHINE_ID) ?: return null, getStringExtra(AGENT_ID) ?: return null)
}
