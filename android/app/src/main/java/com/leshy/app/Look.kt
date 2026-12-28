package com.leshy.app

import android.provider.Settings
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.border
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

val Background = Color(0xff0a1e24)
val Foreground = Color(0xffecf0c1)
val Dim = Color(0xff8ba3ad)
val Alert = Color(0xffff8a3a)
val Line = Color(0xff5f7a84)
val Bright = Color.White
val Claude = Color(0xffd97757)
val Code = Color(0xffe3cd7b)

const val AWAY = "\uDB81\uDC8F"
const val TERMINAL = "\uF489"

private val Cascadia = FontFamily(
    Font(R.font.cascadia, FontWeight.Normal),
    Font(R.font.cascadia_bold, FontWeight.Bold),
)

fun text(color: Color = Foreground, bold: Boolean = false, small: Boolean = false) = TextStyle(
    color = color,
    fontFamily = Cascadia,
    fontWeight = if (bold) FontWeight.Bold else FontWeight.Normal,
    fontSize = if (small) 14.sp else 15.sp,
    lineHeight = 22.sp,
)

@Composable
fun Words(
    words: String,
    modifier: Modifier = Modifier,
    color: Color = Foreground,
    bold: Boolean = false,
    small: Boolean = false,
    lines: Int = Int.MAX_VALUE,
) = BasicText(words, modifier, text(color, bold, small), maxLines = lines, overflow = TextOverflow.Ellipsis)

@Composable
fun Words(words: AnnotatedString, modifier: Modifier = Modifier, lines: Int = 1) = BasicText(words, modifier, text(), maxLines = lines)

fun Modifier.tappable(label: String, enabled: Boolean = true, act: () -> Unit) =
    clickable(enabled, onClickLabel = label, role = Role.Button, onClick = act)

@OptIn(ExperimentalFoundationApi::class)
fun Modifier.holdable(hold: () -> Unit, act: () -> Unit) =
    combinedClickable(onClickLabel = "open", role = Role.Button, onLongClickLabel = "close it", onLongClick = hold, onClick = act)

@Composable
fun still(): Boolean {
    val context = LocalContext.current
    return remember {
        Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
    }
}

@Composable
fun Logo(home: () -> Unit) {
    Box(
        Modifier.size(48.dp).clickable(role = Role.Button, onClick = home).semantics { contentDescription = "home" },
        contentAlignment = Alignment.CenterStart,
    ) {
        Canvas(Modifier.size(24.dp)) {
            val cell = size.width / 12
            fun fill(color: Color, x: Int, y: Int, w: Int, h: Int) =
                drawRect(color, Offset(x * cell, y * cell), Size(w * cell, h * cell))
            fill(Foreground, 0, 0, 7, 2)
            fill(Foreground, 0, 0, 2, 12)
            fill(Foreground, 0, 10, 12, 2)
            fill(Foreground, 10, 5, 2, 7)
            fill(Alert, 7, 0, 5, 2)
            fill(Alert, 10, 0, 2, 5)
        }
    }
}

@Composable
fun Action(label: String, enabled: Boolean = true, modifier: Modifier = Modifier.fillMaxWidth(), quiet: Boolean = false, act: () -> Unit) {
    val lit = enabled && !quiet
    Box(
        modifier.heightIn(min = 52.dp)
            .border(1.dp, if (lit) Foreground else Line, RoundedCornerShape(5.dp))
            .clickable(enabled, role = Role.Button, onClick = act)
            .padding(horizontal = 16.dp, vertical = 14.dp),
        contentAlignment = Alignment.Center,
    ) {
        Words(label, color = if (lit) Foreground else Dim, bold = lit)
    }
}
