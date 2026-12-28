package com.leshy.app

import org.junit.Assert.assertEquals
import org.junit.Test

class NewsTest {
    private val place = Place("x1", "1")
    private val done = row(Standing.Wants, said = "Done.")

    private fun row(standing: Standing, command: String? = null, said: String? = null, away: Boolean = false) =
        Row(Agent("1", "blog", standing, command, said), "x1", away, place)

    private fun after(before: Map<Place, Told>, row: Row, looking: Boolean = false, typing: Boolean = false) =
        news(before, listOf(row), if (row.away) emptySet() else setOf("x1"), looking, typing)

    @Test
    fun anAgentIsAnnouncedOnce() {
        val first = after(emptyMap(), done)
        assertEquals(listOf(done), first.alert)
        assertEquals(News(first.told, emptyList(), emptyList(), emptyList()), after(first.told, done))
        val later = row(Standing.Wants, said = "Done, all of it.")
        assertEquals(News(mapOf(place to later.wants()), emptyList(), listOf(later), emptyList()), after(first.told, later))
        val command = row(Standing.Wants, command = "ls")
        assertEquals(listOf(command), after(first.told, command).alert)
    }

    @Test
    fun anAnsweredAgentIsClearedAndCanWantAgain() {
        val working = after(after(emptyMap(), done).told, row(Standing.Working))
        assertEquals(listOf(place), working.gone)
        assertEquals(listOf(done), after(working.told, done).alert)
    }

    @Test
    fun nothingIsSaidToSomeoneAlreadyThere() {
        val typing = after(emptyMap(), done, typing = true)
        assertEquals(emptyList<Row>(), typing.alert)
        assertEquals(listOf(done), after(typing.told, done).alert)
        val looking = after(emptyMap(), done, looking = true)
        assertEquals(emptyList<Row>(), looking.alert)
        assertEquals(emptyList<Row>(), after(looking.told, done).alert)
        assertEquals(listOf(place), after(after(emptyMap(), done).told, done, looking = true).gone)
    }

    @Test
    fun aLostMachineChangesNothing() {
        val told = after(emptyMap(), done).told
        assertEquals(News(told, emptyList(), emptyList(), emptyList()), after(told, row(Standing.Wants, away = true)))
    }
}
