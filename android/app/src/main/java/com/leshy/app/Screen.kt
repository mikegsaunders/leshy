package com.leshy.app

import org.json.JSONArray
import org.json.JSONObject

private val ALIKE = mapOf(
    '⏵' to "▸",
    '⏴' to "◂",
    '⏸' to "\uf04c",
    '⏹' to "■",
    '⏺' to "●",
    '✔' to "✓",
    '⎿' to "└",
)

data class Stretch(val at: Int, val text: String, val fg: Int?, val bg: Int?, val marks: Int) {
    val bold get() = marks and 1 != 0
    val underlined get() = marks and 2 != 0
    val faint get() = marks and 4 != 0
    val struck get() = marks and 8 != 0
    val italic get() = marks and 16 != 0
    val symbol get() = text.length == 1 && text[0] in '\u2300'..'\u27bf'
    val drawn get() = if (symbol) ALIKE[text[0]] ?: text else text
}

data class Screen(
    val cols: Int = 0,
    val lines: List<List<Stretch>> = emptyList(),
    val cursor: Pair<Int, Int>? = null,
    val above: Int = 0,
    val wheel: Boolean = false,
    val problem: String? = null,
) {
    fun words() = lines.joinToString("\n") { line -> line.joinToString("") { it.text } }.trim()
}

data class Shown(val of: String, val whole: Boolean, val tall: Int, val changed: Map<Int, List<Stretch>>, val screen: Screen) : Heard {
    fun over(before: Screen): Screen {
        val old = if (whole) emptyList() else before.lines
        return screen.copy(lines = List(tall) { changed[it] ?: old.getOrElse(it) { emptyList() } })
    }
}

private fun JSONArray.color(at: Int) = if (isNull(at)) null else getInt(at)

private fun readRuns(line: JSONArray) = (0 until line.length()).map { at ->
    val run = line.getJSONArray(at)
    Stretch(run.getInt(0), run.getString(1), run.color(2), run.color(3), run.getInt(4))
}

fun readShown(heard: JSONObject): Shown {
    val lines = heard.getJSONObject("lines")
    val cursor = heard.optJSONArray("cursor")
    val screen = Screen(
        cols = heard.getInt("cols"),
        cursor = cursor?.let { it.getInt(0) to it.getInt(1) },
        above = heard.getInt("above"),
        wheel = heard.getBoolean("wheel"),
        problem = if (heard.isNull("problem")) null else heard.getString("problem"),
    )
    val changed = lines.keys().asSequence().associate { it.toInt() to readRuns(lines.getJSONArray(it)) }
    return Shown(heard.getString("screen"), heard.getBoolean("whole"), heard.getInt("tall"), changed, screen)
}

fun keystrokes(before: String, now: String): List<Pair<String, Boolean>> {
    val same = before.commonPrefixWith(now).length
    val typed = now.drop(same)
    val rubbed = "\u007f".repeat(before.length - same)
    val pasted = '\n' in typed.trimEnd('\n')
    val keys = if (pasted) rubbed else rubbed + typed.replace("\n", "\r")
    return listOfNotNull(keys.takeIf { it.isNotEmpty() }?.let { it to false }, typed.takeIf { pasted }?.let { it to true })
}

fun controlled(text: String): String {
    val first = text.firstOrNull()?.uppercaseChar() ?: return text
    return if (first in '@'..'_') (first.code and 0x1f).toChar() + text.drop(1) else text
}

fun wheel(lines: Int) = (if (lines > 0) "\u001b[<64;1;1M" else "\u001b[<65;1;1M").repeat(kotlin.math.abs(lines))

fun askToWatch(to: String, cols: Int, rows: Int, back: Int) =
    JSONObject().put("watch", JSONObject().put("to", to).put("cols", cols).put("rows", rows).put("back", back)).toString()

fun askToUnwatch() = "\"unwatch\""

fun askToType(to: String, text: String, paste: Boolean) =
    JSONObject().put("keys", JSONObject().put("to", to).put("text", text).put("paste", paste)).toString()

fun askForShell(cols: Int, rows: Int, number: Long) =
    JSONObject().put("shell", JSONObject().put("cols", cols).put("rows", rows).put("number", number)).toString()

fun askToEnd(to: String, number: Long) =
    JSONObject().put("end", JSONObject().put("to", to).put("number", number)).toString()
