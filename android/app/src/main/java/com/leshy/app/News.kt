package com.leshy.app

data class Told(val command: String?, val text: String)

data class News(val told: Map<Place, Told>, val alert: List<Row>, val refresh: List<Row>, val gone: List<Place>)

fun Row.wants() = Told(agent.command, agent.command ?: agent.said ?: "wants you")

fun news(before: Map<Place, Told>, rows: List<Row>, reached: Set<String>, looking: Boolean, typing: Boolean): News {
    val wanting = rows.filter { !it.away && it.agent.standing == Standing.Wants }
    val still = wanting.map { it.place }.toSet()
    val gone = before.keys.filter { it.machine in reached && it !in still }
    val kept = before - gone.toSet()
    val (known, fresh) = wanting.partition { kept[it.place]?.command == it.agent.command && it.place in kept }
    if (looking) return News(kept + wanting.associate { it.place to it.wants() }, emptyList(), emptyList(), before.keys.toList())
    val refresh = known.filter { kept[it.place] != it.wants() }
    val alert = if (typing) emptyList() else fresh
    return News(kept + (refresh + alert).associate { it.place to it.wants() }, alert, refresh, gone)
}
