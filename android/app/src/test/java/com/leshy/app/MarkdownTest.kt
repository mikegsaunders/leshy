package com.leshy.app

import org.junit.Assert.assertEquals
import org.junit.Test

class MarkdownTest {
    @Test
    fun tablesBecomeListsThatFitAPhone() {
        val table = "| Key | What it does |\n|---|---|\n| **Enter** | Copies |\n| Esc | |"
        val wanted = listOf(
            Block(Kind.Heading, "Enter"),
            Block(Kind.Cell, "What it does: Copies", mark = "•"),
            Block(Kind.Heading, "Esc"),
        )
        assertEquals(wanted, blocks(table))
    }

    @Test
    fun codeKeepsItsLinesAndListsKeepTheirPlace() {
        val text = "Run:\n```sh\ncd here\n  ls | wc\n```\n---\n1. one\n  - two\n\n## Next\nmore\nwords"
        val wanted = listOf(
            Block(Kind.Words, "Run:"),
            Block(Kind.Code, "cd here\n  ls | wc"),
            Block(Kind.Item, "one", 0, "1."),
            Block(Kind.Item, "two", 1, "•"),
            Block(Kind.Heading, "Next"),
            Block(Kind.Words, "more\nwords"),
        )
        assertEquals(wanted, blocks(text))
    }

    @Test
    fun anUnfinishedCodeBlockStillShows() = assertEquals(listOf(Block(Kind.Code, "ls")), blocks("```\nls"))

    @Test
    fun wordsAreInkedByWhatTheyAre() {
        val wanted = listOf(
            Bit("Run ", Ink.Plain), Bit("lsy **ls**", Ink.Code), Bit(" ", Ink.Plain), Bit("now", Ink.Strong),
            Bit(", see ", Ink.Plain), Bit("this", Ink.Link, "https://a.org/b"), Bit(" or ", Ink.Plain),
            Bit("https://c.org/d", Ink.Link, "https://c.org/d"), Bit(".", Ink.Plain),
        )
        assertEquals(wanted, bits("Run `lsy **ls**` **now**, see [this](https://a.org/b) or https://c.org/d."))
    }
}
