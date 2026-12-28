package com.leshy.app

import android.content.ClipboardManager
import android.graphics.Paint
import android.graphics.Typeface
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlin.math.ceil
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.drop

private const val SETTLED = 120L
private const val IDLE = 1_500L
private val HELD = "\u200b".repeat(200)
private val CursorBlock = Color(0xff708284)
private val KEY_ROW = listOf("esc" to "\u001b", "tab" to "\t", "ctrl" to "", "←" to "\u001b[D", "↓" to "\u001b[B", "↑" to "\u001b[A", "→" to "\u001b[C", "^C" to "\u0003", "paste" to "")

private class Letters(regular: Typeface, bold: Typeface, size: Float) {
    val plain = paint(regular, size)
    val strong = paint(bold, size)
    val width = plain.measureText("0".repeat(100)) / 100
    private val metrics = plain.fontMetrics
    val height = ceil(metrics.descent - metrics.ascent)
    val baseline = -metrics.ascent

    private fun paint(face: Typeface, size: Float) = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
        typeface = face
        textSize = size
    }
}

@Composable
private fun letters(): Letters {
    val resources = LocalContext.current.resources
    val size = with(LocalDensity.current) { 13.sp.toPx() }
    return remember(size) { Letters(resources.getFont(R.font.cascadia), resources.getFont(R.font.cascadia_bold), size) }
}

@Composable
fun ColumnScope.Terminal(home: Home, place: Place, reached: Boolean, machine: String) {
    val letters = letters()
    val screen = home.screen
    val shown by rememberUpdatedState(screen)
    val focus = remember { FocusRequester() }
    val keyboard = LocalSoftwareKeyboardController.current
    var held by remember { mutableStateOf(false) }
    var back by remember(place) { mutableIntStateOf(0) }
    var across by remember(place) { mutableFloatStateOf(0f) }
    val type = { text: String, paste: Boolean ->
        back = 0
        home.type(if (held && !paste) controlled(text) else text, paste)
        held = false
    }
    LaunchedEffect(place) { focus.requestFocus() }
    BoxWithConstraints(Modifier.weight(1f).fillMaxWidth().clipToBounds()) {
        val wide = constraints.maxWidth.toFloat()
        val cols = (wide / letters.width).toInt()
        val rows = (constraints.maxHeight / letters.height).toInt()
        LaunchedEffect(place, cols, rows) {
            delay(SETTLED)
            home.watchScreen(place, cols, rows, back)
        }
        LaunchedEffect(place, cols, rows) { snapshotFlow { back }.drop(1).collect { home.watchScreen(place, cols, rows, it) } }
        Box(Modifier.size(1.dp).alpha(0f)) { Typing(focus, type) }
        Canvas(
            Modifier.fillMaxSize()
                .semantics { contentDescription = screen.words() }
                .pointerInput(place) {
                    detectTapGestures {
                        focus.requestFocus()
                        keyboard?.show()
                    }
                }
                .pointerInput(place, wide) {
                    var pulled = 0f
                    detectDragGestures(onDragStart = { pulled = 0f }) { _, by ->
                        val furthest = (shown.cols * letters.width - wide).coerceAtLeast(0f)
                        across = (across - by.x).coerceIn(0f, furthest)
                        pulled += by.y
                        val lines = (pulled / letters.height).toInt()
                        if (lines == 0) return@detectDragGestures
                        pulled -= lines * letters.height
                        if (shown.wheel) home.type(wheel(lines), false) else back = (back + lines).coerceIn(0, shown.above)
                    }
                },
        ) {
            val from = across.coerceIn(0f, (screen.cols * letters.width - wide).coerceAtLeast(0f))
            draw(screen, letters, from)
        }
        if (!reached || screen.problem != null) {
            Words(
                screen.problem.takeIf { reached } ?: "$AWAY can't reach $machine",
                Modifier.padding(vertical = 16.dp),
                Alert,
            )
        }
    }
    val clipboard = LocalContext.current.getSystemService(ClipboardManager::class.java)
    val context = LocalContext.current
    Row(
        Modifier.fillMaxWidth()
            .drawBehind { drawLine(Line, Offset.Zero, Offset(size.width, 0f), 1.dp.toPx()) }
            .horizontalScroll(rememberScrollState()),
    ) {
        for ((name, sends) in KEY_ROW) {
            val armed = name == "ctrl" && held
            Words(
                name,
                Modifier.tappable(name) {
                    when (name) {
                        "ctrl" -> held = !held
                        "paste" -> clipboard.primaryClip?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.coerceToText(context)
                            ?.let { type(it.toString(), true) }
                        else -> type(sends, false)
                    }
                }.padding(horizontal = 14.dp, vertical = 14.dp),
                if (armed) Alert else Dim,
                bold = armed,
            )
        }
    }
}

@Composable
private fun Typing(focus: FocusRequester, type: (String, Boolean) -> Unit) {
    val resting = TextFieldValue(HELD, TextRange(HELD.length))
    var field by remember { mutableStateOf(resting) }
    LaunchedEffect(field.text) {
        delay(IDLE)
        field = resting
    }
    BasicTextField(
        field,
        { now ->
            val sent = keystrokes(field.text, now.text)
            field = now
            sent.forEach { (text, paste) -> type(text, paste) }
        },
        Modifier.focusRequester(focus),
        keyboardOptions = KeyboardOptions(autoCorrectEnabled = false, keyboardType = KeyboardType.Password),
    )
}

private fun DrawScope.draw(screen: Screen, letters: Letters, across: Float) {
    val (wide, tall) = letters.width to letters.height
    fun block(color: Color, col: Int, row: Int, cells: Int) =
        drawRect(color, Offset(col * wide - across, row * tall), Size(cells * wide + 0.5f, tall))
    screen.lines.forEachIndexed { row, line ->
        line.forEachIndexed { index, run ->
            val end = line.getOrNull(index + 1)?.at ?: (run.at + run.text.length)
            run.bg?.let { block(solid(it), run.at, row, end - run.at) }
        }
    }
    screen.cursor?.let { (col, row) -> block(CursorBlock, col, row, 1) }
    drawIntoCanvas { canvas ->
        screen.lines.forEachIndexed { row, line ->
            line.forEachIndexed { index, run ->
                val paint = if (run.bold) letters.strong else letters.plain
                paint.color = (run.fg?.let(::solid) ?: Foreground).copy(alpha = if (run.faint) 0.55f else 1f).toArgb()
                paint.isUnderlineText = run.underlined
                paint.isStrikeThruText = run.struck
                paint.textSkewX = if (run.italic) -0.2f else 0f
                paint.textScaleX = 1f
                val beside = line.getOrNull(index + 1)?.at == run.at + 1
                if (beside && run.symbol) paint.textScaleX = (wide / paint.measureText(run.drawn)).coerceAtMost(1f)
                canvas.nativeCanvas.drawText(run.drawn, run.at * wide - across, row * tall + letters.baseline, paint)
            }
        }
    }
}

private fun solid(color: Int) = Color(0xff000000 or color.toLong())
