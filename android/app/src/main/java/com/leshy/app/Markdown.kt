package com.leshy.app

enum class Kind { Words, Heading, Item, Cell, Code }

data class Block(val kind: Kind, val text: String, val depth: Int = 0, val mark: String = "")

enum class Ink { Plain, Strong, Code, Link }

data class Bit(val text: String, val ink: Ink, val link: String? = null)

private val item = Regex("(\\s*)([-*+]|\\d+[.)])\\s+(.*)")
private val divider = Regex("\\|?\\s*:?-{2,}:?\\s*(\\|\\s*:?-{2,}:?\\s*)*\\|?")
private val rule = Regex("\\s*([-*_])(\\s*\\1){2,}\\s*")
private val marked = Regex("`([^`]+)`|\\*\\*(.+?)\\*\\*|\\[([^\\]]+)]\\((https?://[^)\\s]+)\\)|(https?://[^\\s<>`\"]+[^\\s<>`\".,;:!?)*])")

private fun cells(line: String) = line.trim().trim('|').split(Regex("(?<!\\\\)\\|")).map { it.trim().replace("\\|", "|") }

fun blocks(text: String): List<Block> {
    val lines = text.lines()
    val found = mutableListOf<Block>()
    val words = mutableListOf<String>()
    fun endWords() {
        if (words.isNotEmpty()) found += Block(Kind.Words, words.joinToString("\n"))
        words.clear()
    }
    var at = 0
    while (at < lines.size) {
        val line = lines[at]
        val listed = item.matchEntire(line)
        when {
            line.trimStart().startsWith("```") -> {
                endWords()
                val code = lines.drop(at + 1).takeWhile { !it.trimStart().startsWith("```") }
                found += Block(Kind.Code, code.joinToString("\n").trimIndent())
                at += code.size + 1
            }
            line.trimStart().startsWith("|") && lines.getOrNull(at + 1)?.trim()?.matches(divider) == true -> {
                endWords()
                val heads = cells(line)
                val rows = lines.drop(at + 2).takeWhile { it.trimStart().startsWith("|") }
                for (row in rows.map(::cells)) {
                    found += Block(Kind.Heading, row.first().replace("**", ""))
                    row.zip(heads).drop(1).filter { it.first.isNotEmpty() }.forEach { (cell, head) ->
                        found += Block(Kind.Cell, if (head.isEmpty()) cell else "$head: $cell", mark = "•")
                    }
                }
                at += rows.size + 1
            }
            line.isBlank() || line.matches(rule) -> endWords()
            line.startsWith("#") && line.trimStart('#').startsWith(" ") -> {
                endWords()
                found += Block(Kind.Heading, line.trimStart('#').trim().replace("**", ""))
            }
            listed != null -> {
                endWords()
                val (space, mark, rest) = listed.destructured
                found += Block(Kind.Item, rest, (space.length / 2).coerceAtMost(3), if (mark[0].isDigit()) mark else "•")
            }
            else -> words += line.trim().removePrefix("> ")
        }
        at++
    }
    endWords()
    return found
}

fun bits(text: String): List<Bit> {
    val found = mutableListOf<Bit>()
    var end = 0
    for (match in marked.findAll(text)) {
        if (match.range.first > end) found += Bit(text.substring(end, match.range.first), Ink.Plain)
        val (code, strong, label, target, bare) = match.destructured
        found += when {
            code.isNotEmpty() -> Bit(code, Ink.Code)
            strong.isNotEmpty() -> Bit(strong.replace("`", ""), Ink.Strong)
            label.isNotEmpty() -> Bit(label, Ink.Link, target)
            else -> Bit(bare, Ink.Link, bare)
        }
        end = match.range.last + 1
    }
    if (end < text.length) found += Bit(text.substring(end), Ink.Plain)
    return found
}
