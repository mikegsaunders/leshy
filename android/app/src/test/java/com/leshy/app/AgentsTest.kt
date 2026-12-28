package com.leshy.app

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class AgentsTest {
    private val line = """{"machine":"s1","agents":[
        {"id":"1","name":"blog","state":"quiet"},
        {"id":"2","name":"scans","state":"wants","command":"sudo dnf upgrade"},
        {"id":"3","name":"import","state":"working"},
        {"id":"4","name":"odd","state":"something new"}]}"""

    @Test
    fun agentsAreReadAndKept() {
        val agents = readAgents(line)
        assertEquals(Agent("2", "scans", Standing.Wants, "sudo dnf upgrade"), agents[1])
        assertEquals(Standing.Quiet, agents[3].standing)
        assertEquals(agents, readAgents(writeAgents(agents)))
    }

    @Test
    fun missingWordsAreNotTheWordNull() {
        val agent = readAgents("""{"agents":[{"id":"1","name":"a","suggests":null,"ready":false}]}""").single()
        assertEquals(Agent("1", "a", Standing.Quiet, answers = true), agent)
    }

    @Test
    fun aBoxIsReadAndAnswered() {
        val line = """{"open":"7","box":{"ask":"9","from":"claude","command":"ls","why":"to see","folder":"~","running":true,
            "shows":"Password:","secret":true,"asks":true}}"""
        val asking = Asking("9", "claude", "ls", "to see", "~", running = true, shows = "Password:", secret = true, asks = true)
        assertEquals(Boxed("7", asking), hear(line))
        assertEquals(Boxed("7", null), hear("""{"open":"7","box":null}"""))
        val typed = JSONObject(askToAct("7", "9", Type("a b", true), 4)).getJSONObject("act")
        assertEquals("a b", typed.getJSONObject("act").getJSONObject("type").getString("text"))
        assertEquals("run", JSONObject(askToAct("7", "9", Run, 4)).getJSONObject("act").getString("act"))
    }

    @Test
    fun conversationsAndAnswersAreToldApart() {
        val talk = """{"open":"7","talk":[{"mine":true,"text":"go"},{"mine":false,"text":"Done."}]}"""
        assertEquals(Talk("7", listOf(Turn(true, "go"), Turn(false, "Done."))), hear(talk))
        assertEquals(Sent(3, null), hear("""{"sent":3,"problem":null}"""))
        assertEquals(Sent(4, "Something is already typed there."), hear("""{"sent":4,"problem":"Something is already typed there."}"""))
        assertEquals(4, (hear(line) as Everyone).agents.size)
    }

    @Test
    fun aProjectIsNamedAndBegun() {
        assertEquals("my-new-blog", asProjectName(" my new  blog"))
        assertEquals(listOf(true, true, false, false, false, false), listOf("blog", "a.b_c-2", "", "../x", ".git", "-rf").map(::isProjectName))
        val asked = JSONObject(askToBegin("blog", "line one\nline two", 5)).getJSONObject("begin")
        assertEquals("line one\nline two", asked.getString("prompt"))
        assertEquals(Sent(5, null, "9"), hear("""{"sent":5,"problem":null,"began":"9"}"""))
        assertEquals(false, (hear(line) as Everyone).begins)
    }

    @Test
    fun nearbyMachinesAreOptional() {
        assertEquals(emptyList<Nearby>(), readNearby(line))
        val near = """{"agents":[],"nearby":[{"name":"mini","address":"mini.t.ts.net"}]}"""
        assertEquals(listOf(Nearby("mini", "mini.t.ts.net")), readNearby(near))
    }

    @Test
    fun whatWantsYouComesFirstAndAwayComesLast() {
        val rows = readAgents(line).map { Row(it, "s1", away = it.name == "odd", Place("s1", it.id)) }
        assertEquals(listOf("scans", "import", "blog", "odd"), inOrder(rows).map { it.agent.name })
    }

    @Test
    fun machinesAreTypedAsForSsh() {
        assertEquals(Machine("anna", "s1.tail.ts.net"), readMachine(" anna@s1.tail.ts.net "))
        assertEquals("s1", readMachine("anna@s1.tail.ts.net")?.name)
        assertEquals("100.64.0.7", readMachine("anna@100.64.0.7")?.name)
        listOf("s1", "@s1", "anna@", "anna@s1; rm", "-o@s1", "anna@s1:0").forEach { assertNull(it, readMachine(it)) }
        val machines = listOf(Machine("anna", "s1", "ssh-ed25519 AAAA", called = "laptop"), Machine("anna", "mini", port = 2222))
        assertEquals(machines[1], readMachine("anna@mini:2222"))
        assertEquals(machines, readMachines(writeMachines(machines)))
    }
}
