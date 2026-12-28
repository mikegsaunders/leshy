package com.leshy.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ScreenTest {
    private val whole = """{"screen":"7","whole":true,"cols":10,"tall":3,"lines":{"0":[[0,"ls",16711680,null,1]],"2":[[0,"$ ",null,null,0]]},
        "cursor":[2,2],"above":4,"wheel":false,"problem":null}"""

    @Test
    fun onlyWhatChangedIsSent() {
        val first = (hear(whole) as Shown).over(Screen())
        assertEquals(listOf(Stretch(0, "ls", 16711680, null, 1)), first.lines[0])
        assertEquals(emptyList<Stretch>(), first.lines[1])
        assertEquals("ls\n\n$", first.words())
        val next = hear("""{"screen":"7","whole":false,"cols":10,"tall":4,"lines":{"1":[[0,"a",null,null,0]]},"cursor":null,"above":5,"wheel":true,"problem":null}""")
        val second = (next as Shown).over(first)
        assertEquals(listOf("ls", "a", "$ ", ""), second.lines.map { line -> line.joinToString("") { it.text } })
        assertNull(second.cursor)
    }

    @Test
    fun whatIsTypedBecomesKeys() {
        assertEquals(emptyList<Any>(), keystrokes("ab", "ab"))
        assertEquals(listOf("c" to false), keystrokes("ab", "abc"))
        assertEquals(listOf("\r" to false), keystrokes("ab", "ab\n"))
        assertEquals(listOf("\u007f" to false), keystrokes("ab", "a"))
        assertEquals(listOf("\u007f\u007fxy" to false), keystrokes("abc", "axy"))
        assertEquals(listOf("one\ntwo" to true), keystrokes("", "one\ntwo"))
        assertEquals("\u0003", controlled("c"))
        assertEquals("1", controlled("1"))
    }

    @Test
    fun symbolsTheFontLacksAreDrawnWithItsOwn() {
        assertEquals("▸", Stretch(0, "⏵", null, null, 0).drawn)
        assertEquals("✻", Stretch(0, "✻", null, null, 0).drawn)
        assertEquals("ls", Stretch(0, "ls", null, null, 0).drawn)
    }

    @Test
    fun linesArriveInPieces() {
        val heard = mutableListOf<String>()
        val lines = Lines(heard::add)
        val sent = "one\ntwo ❯\n\nthr".toByteArray()
        for (byte in sent) lines.add(byteArrayOf(byte), 1)
        assertEquals(listOf("one", "two ❯", ""), heard)
        lines.add("ee\nfour\n".toByteArray(), 8)
        assertEquals(listOf("one", "two ❯", "", "three", "four"), heard)
    }

    @Test
    fun shellsAreListedApartFromAgents() {
        val everyone = hear("""{"agents":[],"shells":[{"id":"3","name":"blog","doing":"vim"}]}""") as Everyone
        assertEquals(Agent("3", "blog", Standing.Quiet, said = "vim", shell = true), everyone.shells!!.single())
        assertNull((hear("""{"agents":[]}""") as Everyone).shells)
    }
}
