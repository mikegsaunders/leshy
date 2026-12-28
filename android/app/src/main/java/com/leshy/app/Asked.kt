package com.leshy.app

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.AnimationVector1D
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathMeasure
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.flow.first

private const val DRAWING = 450
private const val FADING = 500

@Composable
fun Framed(title: @Composable (Modifier) -> Unit, drawn: Animatable<Float, AnimationVector1D> = remember { Animatable(0f) }, inside: @Composable () -> Unit) {
    val still = still()
    val faded = remember { Animatable(0f) }
    LaunchedEffect(Unit) {
        drawn.animateTo(1f, tween(DRAWING, easing = LinearEasing))
        if (!still) faded.animateTo(1f, tween(FADING, delayMillis = 120))
    }
    Box(Modifier.fillMaxWidth().padding(top = 8.dp)) {
        Column(
            Modifier.fillMaxWidth().padding(top = 11.dp)
                .drawBehind { border(if (still) 1f else drawn.value, if (still) 1f else faded.value) }
                .padding(start = 16.dp, end = 16.dp, top = 22.dp, bottom = 16.dp),
        ) { inside() }
        title(Modifier.padding(start = 12.dp).background(Background).padding(horizontal = 8.dp))
    }
}

@Composable
fun Asked(home: Home, asking: Asking) {
    val drawn = remember { Animatable(0f) }
    var typed by remember(asking.secret, asking.asks) { mutableStateOf("") }
    var answered by remember { mutableStateOf(false) }
    val scroll = rememberScrollState()
    var read by remember { mutableStateOf(false) }
    LaunchedEffect(scroll) {
        snapshotFlow { scroll.maxValue != Int.MAX_VALUE && !scroll.canScrollForward }.first { it }
        read = true
    }
    val answer = {
        if (!home.sending && asking.asks) {
            home.act(asking.ask, Type(typed, asking.secret))
            typed = ""
            answered = true
        }
    }
    val title: @Composable (Modifier) -> Unit = {
        if (asking.running) Working("running", it, dot = false) else Words("${asking.from} wants to run", it, Alert, bold = true)
    }
    Framed(title, drawn) { Inside(asking, scroll, typed, home.sending, asking.secret || answered, answer) { typed = it } }
    if (!asking.running && !read) Words("scroll to see it all", Modifier.padding(top = 12.dp), Dim, small = true)
    home.unsent?.let { Words(it, Modifier.padding(top = 12.dp), Alert, small = true) }
    Row(Modifier.fillMaxWidth().padding(top = 14.dp), Arrangement.spacedBy(12.dp)) {
        val (first, second) = Modifier.weight(1f) to Modifier.weight(1.6f)
        if (asking.running) {
            Action("stop it", !home.sending, first, quiet = true) { home.act(asking.ask, Stop) }
            Action("send", !home.sending && asking.asks, second, act = answer)
        } else {
            val ready = !home.sending && drawn.value == 1f
            Action("dismiss", ready, first, quiet = true) { home.act(asking.ask, Dismiss) }
            Action("run", ready && read, second) { home.act(asking.ask, Run) }
        }
    }
}

@Composable
private fun Inside(asking: Asking, scroll: ScrollState, typed: String, sending: Boolean, eager: Boolean, answer: () -> Unit, change: (String) -> Unit) {
    val keyboard = with(LocalDensity.current) { WindowInsets.ime.getBottom(this).toDp() }
    val tallest = (LocalConfiguration.current.screenHeightDp.dp - keyboard) * 0.4f
    LaunchedEffect(asking.running) { scroll.scrollTo(0) }
    Column(Modifier.fillMaxWidth().heightIn(max = tallest).verticalScroll(scroll, reverseScrolling = asking.running)) {
        Words(asking.command, bold = true)
        Spacer(Modifier.height(14.dp))
        if (asking.why.isNotEmpty()) Words(asking.why, color = Dim)
        Words("in ${asking.folder}", color = Dim)
        if (asking.shows.isNotEmpty()) Words(asking.shows, Modifier.padding(top = 14.dp))
    }
    if (!asking.asks) return
    val focus = remember { FocusRequester() }
    LaunchedEffect(asking.secret) { if (eager) focus.requestFocus() }
    BasicTextField(
        typed, change,
        Modifier.fillMaxWidth().focusRequester(focus)
            .onPreviewKeyEvent { pressed ->
                val enter = pressed.key == Key.Enter || pressed.key == Key.NumPadEnter
                if (enter && pressed.type == KeyEventType.KeyUp) answer()
                enter
            }
            .drawBehind { drawLine(Foreground, Offset(0f, size.height), Offset(size.width, size.height), 1.dp.toPx()) }
            .padding(vertical = 13.dp),
        readOnly = sending,
        textStyle = text(),
        singleLine = true,
        cursorBrush = SolidColor(Alert),
        visualTransformation = if (asking.secret) PasswordVisualTransformation() else VisualTransformation.None,
        keyboardOptions = KeyboardOptions(
            capitalization = KeyboardCapitalization.None,
            autoCorrectEnabled = false,
            keyboardType = if (asking.secret) KeyboardType.Password else KeyboardType.Ascii,
            imeAction = ImeAction.Send,
        ),
        keyboardActions = KeyboardActions(onSend = { answer() }),
    )
}

private fun DrawScope.border(drawn: Float, faded: Float) {
    val round = 5.dp.toPx()
    val turn = Size(round * 2, round * 2)
    val corner = Rect(Offset(size.width - round * 2, 0f), turn)
    val overTop = Path().apply {
        moveTo(0f, size.height - round)
        lineTo(0f, round)
        arcTo(Rect(Offset.Zero, turn), 180f, 90f, false)
        lineTo(size.width - round, 0f)
        arcTo(corner, 270f, 45f, false)
    }
    val underneath = Path().apply {
        arcTo(Rect(Offset(0f, size.height - round * 2), turn), 180f, -90f, true)
        lineTo(size.width - round, size.height)
        arcTo(Rect(Offset(size.width - round * 2, size.height - round * 2), turn), 90f, -90f, false)
        lineTo(size.width, round)
        arcTo(corner, 0f, -45f, false)
    }
    val stroke = Stroke(1.dp.toPx())
    val lit = 48.dp.toPx()
    for (path in listOf(overTop, underneath)) {
        val measure = PathMeasure().apply { setPath(path, false) }
        val end = measure.length * drawn
        val from = measure.length - lit
        val plain = Path().also { measure.getSegment(0f, end.coerceAtMost(from), it) }
        drawPath(plain, Line, style = stroke)
        if (end > from) {
            val bright = Path().also { measure.getSegment(from, end, it) }
            drawPath(bright, lerp(Alert, Line, faded), style = stroke)
        }
    }
}
