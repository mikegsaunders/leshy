package com.leshy.app

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.unit.dp

@Composable
fun Ending(home: Home, row: com.leshy.app.Row) {
    val shell = row.agent.shell
    BackHandler { home.keepIt() }
    Box(
        Modifier.fillMaxSize().background(Background.copy(alpha = 0.85f))
            .pointerInput(Unit) { detectTapGestures { home.keepIt() } }.padding(horizontal = 20.dp),
        contentAlignment = Alignment.Center,
    ) {
        Column(Modifier.fillMaxWidth().background(Background).pointerInput(Unit) { detectTapGestures { } }) {
            Framed({ Words("close ${row.agent.name}?", it, Bright, bold = true) }) {
                if (row.agent.standing == Standing.Working) {
                    Words("It's still working.", color = Alert)
                    Spacer(Modifier.height(14.dp))
                }
                Words(if (shell) "Ends the shell and closes its tab on ${row.machine}." else "Ends Claude and closes its tab on ${row.machine}.")
                if (!shell) Words("The conversation and files are kept.", Modifier.padding(top = 14.dp), Dim)
                home.notEnded?.let { Words(it, Modifier.padding(top = 14.dp), Alert) }
            }
            Row(Modifier.fillMaxWidth().padding(top = 14.dp), Arrangement.spacedBy(12.dp)) {
                Action("keep it", modifier = Modifier.weight(1f), quiet = true) { home.keepIt() }
                Action(if (home.ending) "closing…" else "close", !home.ending, Modifier.weight(1.6f)) { home.end() }
            }
        }
    }
}
