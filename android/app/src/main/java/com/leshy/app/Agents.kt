package com.leshy.app

import org.json.JSONArray
import org.json.JSONObject

enum class Standing { Wants, Working, Quiet }

data class Agent(
    val id: String,
    val name: String,
    val standing: Standing,
    val command: String? = null,
    val said: String? = null,
    val suggests: String? = null,
    val answers: Boolean = false,
    val shell: Boolean = false,
)

data class Turn(val mine: Boolean, val text: String)

sealed interface Heard

data class Everyone(val agents: List<Agent>, val nearby: List<Nearby>, val typing: Boolean = false, val begins: Boolean = false, val shells: List<Agent>? = null) : Heard

data class Talk(val open: String, val turns: List<Turn>) : Heard

data class Asking(
    val ask: String,
    val from: String,
    val command: String,
    val why: String,
    val folder: String,
    val running: Boolean = false,
    val shows: String = "",
    val secret: Boolean = false,
    val asks: Boolean = false,
)

data class Boxed(val open: String, val inside: Asking?) : Heard

data class Sent(val number: Long, val problem: String?, val began: String? = null) : Heard

data class Machine(
    val user: String,
    val address: String,
    val hostKey: String? = null,
    val port: Int = 22,
    val called: String? = null,
) {
    val name get() = called ?: if (address.first().isDigit()) address else address.substringBefore('.')
    val id get() = if (port == 22) "$user@$address" else "$user@$address:$port"
}

data class Nearby(val name: String, val address: String)

data class Place(val machine: String, val agent: String)

data class Row(val agent: Agent, val machine: String, val away: Boolean, val place: Place)

private fun JSONObject.words(name: String) = if (isNull(name)) null else optString(name).ifEmpty { null }

private fun readShells(heard: JSONObject): List<Agent>? {
    val shells = heard.optJSONArray("shells") ?: return null
    return (0 until shells.length()).map(shells::getJSONObject).map {
        Agent(it.getString("id"), it.getString("name"), Standing.Quiet, said = it.words("doing"), shell = true)
    }
}

fun readAgents(line: String): List<Agent> {
    val agents = JSONObject(line).getJSONArray("agents")
    return (0 until agents.length()).map { index ->
        val agent = agents.getJSONObject(index)
        Agent(
            id = agent.getString("id"),
            name = agent.getString("name"),
            standing = when (agent.optString("state")) {
                "wants" -> Standing.Wants
                "working" -> Standing.Working
                else -> Standing.Quiet
            },
            command = agent.words("command"),
            said = agent.words("said"),
            suggests = agent.words("suggests"),
            answers = agent.has("ready"),
        )
    }
}

fun readNearby(line: String): List<Nearby> {
    val nearby = JSONObject(line).optJSONArray("nearby") ?: return emptyList()
    return (0 until nearby.length()).map { index ->
        nearby.getJSONObject(index).let { Nearby(it.getString("name"), it.getString("address")) }
    }
}

fun hear(line: String): Heard {
    val heard = JSONObject(line)
    if (heard.has("sent")) {
        return Sent(heard.getLong("sent"), heard.words("problem"), heard.words("began"))
    }
    if (heard.has("screen")) return readShown(heard)
    if (heard.has("box")) {
        val inside = heard.optJSONObject("box")?.let {
            Asking(
                it.getString("ask"), it.getString("from"), it.getString("command"), it.getString("why"), it.getString("folder"),
                it.getBoolean("running"), it.getString("shows"), it.getBoolean("secret"), it.getBoolean("asks"),
            )
        }
        return Boxed(heard.getString("open"), inside)
    }
    if (heard.has("talk")) {
        val talk = heard.getJSONArray("talk")
        val turns = (0 until talk.length()).map { at ->
            talk.getJSONObject(at).let { Turn(it.getBoolean("mine"), it.getString("text")) }
        }
        return Talk(heard.getString("open"), turns)
    }
    return Everyone(readAgents(line), readNearby(line), heard.optBoolean("typing"), heard.optBoolean("begins"), readShells(heard))
}

fun askToOpen(id: String) = JSONObject().put("open", id).toString()

fun askToClose() = JSONObject.quote("close")

fun askToRest(rest: Boolean) = JSONObject().put("rest", rest).toString()

fun askToReply(to: String, text: String, number: Long) =
    JSONObject().put("reply", JSONObject().put("to", to).put("text", text).put("number", number)).toString()

fun askToBegin(name: String, prompt: String, number: Long) =
    JSONObject().put("begin", JSONObject().put("name", name).put("prompt", prompt).put("number", number)).toString()

fun asProjectName(typed: String) = typed.trimStart().replace(Regex("\\s+"), "-")

fun isProjectName(name: String) = Regex("[A-Za-z0-9][A-Za-z0-9._-]{0,63}").matches(name)

sealed interface Act

data object Run : Act

data object Dismiss : Act

data object Stop : Act

data class Type(val text: String, val secret: Boolean) : Act

fun askToAct(to: String, ask: String, act: Act, number: Long): String {
    val named: Any = when (act) {
        Run -> "run"
        Dismiss -> "dismiss"
        Stop -> "stop"
        is Type -> JSONObject().put("type", JSONObject().put("text", act.text).put("secret", act.secret))
    }
    val asked = JSONObject().put("to", to).put("ask", ask).put("act", named).put("number", number)
    return JSONObject().put("act", asked).toString()
}

fun writeAgents(agents: List<Agent>): String {
    val all = agents.map {
        JSONObject().put("id", it.id).put("name", it.name).put("state", it.standing.name.lowercase())
            .put("command", it.command).put("said", it.said)
    }
    return JSONObject().put("agents", JSONArray(all)).toString()
}

fun readMachine(typed: String): Machine? {
    val plain = "[A-Za-z0-9_][A-Za-z0-9._-]*"
    val (user, address, port) = Regex("($plain)@($plain)(?::(\\d{1,5}))?").matchEntire(typed.trim())?.destructured
        ?: return null
    return Machine(user, address, port = port.ifEmpty { "22" }.toInt()).takeIf { it.port in 1..65535 }
}

fun writeMachines(machines: List<Machine>): String = JSONArray(
    machines.map { JSONObject().put("user", it.user).put("address", it.address).put("hostKey", it.hostKey).put("port", it.port)
            .put("called", it.called)
    },
).toString()

fun readMachines(text: String): List<Machine> {
    val machines = JSONArray(text)
    return (0 until machines.length()).map { index ->
        val machine = machines.getJSONObject(index)
        val hostKey = machine.optString("hostKey").ifEmpty { null }
        val called = machine.optString("called").ifEmpty { null }
        Machine(machine.getString("user"), machine.getString("address"), hostKey, machine.optInt("port", 22), called)
    }
}

fun inOrder(rows: List<Row>): List<Row> = rows.sortedBy {
    when {
        it.away -> 3
        it.agent.standing == Standing.Wants -> 0
        it.agent.standing == Standing.Working -> 1
        else -> 2
    }
}
