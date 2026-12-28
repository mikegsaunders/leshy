package com.leshy.app

import android.app.Application
import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.os.SystemClock
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import com.trilead.ssh2.Connection
import java.io.IOException
import java.io.OutputStream
import java.util.concurrent.ConcurrentHashMap
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.launch
import kotlinx.coroutines.runInterruptible
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import org.json.JSONException

private const val TAILSCALE = "com.tailscale.ipn"
private const val SOONEST = 1_000L
private data class Awaited(val number: Long, val place: Place, val reply: Boolean)
private data class Starting(val number: Long, val machine: String, val prompt: String)
private data class Begun(val place: Place, val problem: String?)

private const val USUAL_COLS = 45
private const val USUAL_ROWS = 30
private const val LATEST = 15_000L
private const val LATEST_AT_REST = 300_000L
private const val ANSWERS_WITHIN = 8_000L
private const val LONGEST_SILENCE = 25_000L
private const val LONGEST_SILENCE_AT_REST = 600_000L
private const val MAY_HAVE_STARTED = "The connection dropped. It may have started anyway."
private const val NOT_CLOSED = "The connection dropped. It may not have closed."
private const val DROPPED = "The connection dropped. It may not have been sent."

data class Seen(val agents: List<Agent>, val here: Boolean, val problem: String? = null, val nearby: List<Nearby> = emptyList(), val typing: Boolean = false, val begins: Boolean = false, val shells: List<Agent>? = null) {
    val terminals get() = here && shells != null
}

class Home(private val app: Application) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val lanes = ConcurrentHashMap<String, CoroutineDispatcher>()
    val notices = Notices(app)
    private var told = emptyMap<Place, Told>()
    private val watching = Mutex()
    private var changed = emptyList<Channel<Unit>>()

    @Volatile
    private var looking = false

    @Volatile
    private var lookedAt = 0L
    private val kept = app.getSharedPreferences("home", Context.MODE_PRIVATE)
    private val networks = app.getSystemService(ConnectivityManager::class.java)

    var machines by mutableStateOf(readMachines(kept.getString("machines", "[]")!!))
        private set
    var tried by mutableStateOf(false)
        private set
    var vpn by mutableStateOf(true)
        private set
    val seen = mutableStateMapOf<String, Seen>()

    private val links = ConcurrentHashMap<String, OutputStream>()
    private val drafts = mutableStateMapOf<Place, String>()
    private var number = System.currentTimeMillis()
    private var awaiting by mutableStateOf<Awaited?>(null)
    var open by mutableStateOf<Place?>(null)
        private set
    var talk by mutableStateOf<List<Turn>?>(null)
        private set
    var box by mutableStateOf<Asking?>(null)
        private set
    var unsent by mutableStateOf<String?>(null)
        private set
    private var starting by mutableStateOf<Starting?>(null)
    private var started by mutableStateOf<Begun?>(null)
    var notStarted by mutableStateOf<String?>(null)
        private set
    val beginning get() = starting != null || started != null
    val beginners get() = machines.filter { seen[it.id]?.run { here && begins } == true }
    val lastBegunOn get() = beginners.find { it.id == kept.getString("begun on", null) } ?: beginners.firstOrNull()
    private var opening by mutableStateOf<Long?>(null)
    private var openingOn: String? = null
    var terminal by mutableStateOf<Place?>(null)
        private set
    var screen by mutableStateOf(Screen())
        private set
    private var view: String? = null
    var toEnd by mutableStateOf<Place?>(null)
        private set
    private var endingAs by mutableStateOf<Long?>(null)
    var notEnded by mutableStateOf<String?>(null)
        private set
    val ending get() = endingAs != null
    val openingShell get() = opening != null
    val shells
        get() = machines.flatMap { machine ->
            val now = seen[machine.id]
            now?.shells.orEmpty().map { Row(it, machine.name, now?.here != true && tried, Place(machine.id, it.id)) }
        }

    fun terminals(machine: String) = seen[machine]?.terminals == true

    val sending get() = awaiting != null
    var draft
        get() = drafts[open].orEmpty()
        set(words) {
            open?.let { drafts[it] = words }
            unsent = null
        }

    val rows
        get() = inOrder(
            machines.flatMap { machine ->
                val now = seen[machine.id]
                now?.agents.orEmpty().map { Row(it, machine.name, now?.here != true && tried, Place(machine.id, it.id)) }
            },
        )
    val nearby
        get() = machines.flatMap { machine ->
            val known = machines.map { it.address.substringBefore('.') }
            seen[machine.id]?.nearby.orEmpty().filter { it.name !in known }.map { machine.user to it }
        }.distinctBy { (_, near) -> near.address }.sortedBy { (_, near) -> near.name }
    val problems get() = machines.mapNotNull { seen[it.id]?.problem }
    val tailscale
        get() = app.packageManager.getLaunchIntentForPackage(TAILSCALE)
            .takeIf { !vpn && tried && machines.isNotEmpty() && machines.none { seen[it.id]?.here == true } }

    init {
        for (machine in machines) {
            val last = kept.getString(machine.id, null) ?: continue
            seen[machine.id] = Seen(readAgents(last), here = false)
        }
    }

    fun look(now: Boolean) {
        if (now) lookedAt = SystemClock.elapsedRealtime()
        looking = now
        links.keys.forEach { ask(it, askToRest(!now)) }
        if (now) changed.forEach { it.trySend(Unit) }
        tell()
    }

    private fun tooQuiet(since: Long): Boolean {
        val now = SystemClock.elapsedRealtime()
        return when {
            !looking -> now - since > LONGEST_SILENCE_AT_REST
            since < lookedAt -> now - lookedAt > ANSWERS_WITHIN
            else -> now - since > LONGEST_SILENCE
        }
    }

    private fun tell() {
        val reached = machines.map { it.id }.filter { seen[it]?.here == true }.toSet()
        val news = news(told, rows, reached, looking, typing = reached.any { seen[it]?.typing == true })
        told = news.told
        news.gone.forEach(notices::clear)
        news.alert.forEach { notices.clear(it.place); notices.post(it) }
        news.refresh.forEach(notices::post)
    }

    fun open(place: Place) {
        open = place
        talk = null
        box = null
        unsent = null
        ask(place.machine, askToOpen(place.agent))
    }

    fun close() {
        open?.let { ask(it.machine, askToClose()) }
        open = null
        talk = null
        box = null
    }

    fun openShell(machine: Machine) {
        if (openingShell) return
        number += 1
        notStarted = null
        opening = number
        openingOn = machine.id
        ask(machine.id, askForShell(USUAL_COLS, USUAL_ROWS, number))
    }

    fun openTerminal(place: Place) {
        screen = Screen()
        terminal = place
    }

    fun closeTerminal() {
        terminal?.let { ask(it.machine, askToUnwatch()) }
        terminal = null
        view = null
    }

    fun watchScreen(place: Place, cols: Int, rows: Int, back: Int) {
        if (terminal != place) return
        val line = askToWatch(place.agent, cols, rows, back)
        view = line
        ask(place.machine, line)
    }

    fun type(text: String, paste: Boolean) {
        val place = terminal?.takeIf { seen[it.machine]?.here == true } ?: return
        ask(place.machine, askToType(place.agent, text, paste))
    }

    fun askAboutEnding(place: Place) {
        if (!terminals(place.machine)) return
        notEnded = null
        toEnd = place
    }

    fun keepIt() {
        toEnd = null
        endingAs = null
        notEnded = null
    }

    fun end() {
        val place = toEnd ?: return
        if (ending) return
        number += 1
        notEnded = null
        endingAs = number
        ask(place.machine, askToEnd(place.agent, number))
    }

    fun reply() = send(reply = true) { place, number -> askToReply(place.agent, draft, number) }

    fun act(ask: String, act: Act) = send(reply = false) { place, number -> askToAct(place.agent, ask, act, number) }

    fun begin(machine: Machine, name: String, prompt: String) {
        if (beginning) return
        number += 1
        notStarted = null
        starting = Starting(number, machine.id, prompt)
        kept.edit().putString("begun on", machine.id).apply()
        ask(machine.id, askToBegin(name, prompt, number))
    }

    fun forgetProblem() {
        notStarted = null
    }

    private fun begun(from: Starting, heard: Sent) {
        starting = null
        if (heard.began == null) {
            notStarted = heard.problem ?: MAY_HAVE_STARTED
            return
        }
        val place = Place(from.machine, heard.began)
        if (heard.problem != null) drafts[place] = from.prompt
        started = Begun(place, heard.problem)
        showStarted()
    }

    private fun showStarted() {
        val (place, problem) = started ?: return
        if (rows.none { it.place == place }) return
        started = null
        open(place)
        unsent = problem
    }

    private fun send(reply: Boolean, line: (Place, Long) -> String) {
        val place = open ?: return
        if (sending) return
        number += 1
        unsent = null
        awaiting = Awaited(number, place, reply)
        ask(place.machine, line(place, number))
    }

    private fun ask(machine: String, line: String) {
        scope.launch(lanes.getOrPut(machine) { Dispatchers.IO.limitedParallelism(1) }) {
            try {
                val link = links[machine] ?: throw IOException("away")
                synchronized(link) {
                    link.write("$line\n".toByteArray())
                    link.flush()
                }
            } catch (e: IOException) {
                withContext(Dispatchers.Main) { dropped(machine) }
            }
        }
    }

    private fun dropped(machine: String) {
        if (starting?.machine == machine) {
            starting = null
            notStarted = MAY_HAVE_STARTED
        }
        if (started?.place?.machine == machine) started = null
        if (openingOn == machine && openingShell) {
            opening = null
            notStarted = MAY_HAVE_STARTED
        }
        if (toEnd?.machine == machine && ending) {
            endingAs = null
            notEnded = NOT_CLOSED
        }
        if (awaiting?.place?.machine != machine) return
        awaiting = null
        unsent = DROPPED
    }

    private fun take(machine: Machine, heard: Heard) {
        when (heard) {
            is Everyone -> {
                seen[machine.id] = Seen(heard.agents, here = true, nearby = heard.nearby, typing = heard.typing, begins = heard.begins, shells = heard.shells)
                tried = true
                keep(machine, heard.agents)
                tell()
                showStarted()
                toEnd?.takeIf { ending && (rows + shells).none { row -> row.place == it } }?.let { keepIt() }
            }
            is Talk -> if (open == Place(machine.id, heard.open)) talk = heard.turns
            is Shown -> if (terminal == Place(machine.id, heard.of)) screen = heard.over(screen)
            is Boxed -> if (open == Place(machine.id, heard.open)) box = heard.inside
            is Sent -> if (heard.number == opening) {
                opening = null
                notStarted = heard.problem
                heard.began?.let { openTerminal(Place(machine.id, it)) }
            } else if (heard.number == endingAs) {
                if (heard.problem != null) endingAs = null
                notEnded = heard.problem
            } else starting?.takeIf { it.number == heard.number }?.let { begun(it, heard) } ?: awaiting?.takeIf { it.number == heard.number }?.let { (_, place, reply) ->
                awaiting = null
                if (heard.problem != null && open == place) unsent = heard.problem
                if (heard.problem == null && reply) drafts.remove(place)
            }
        }
    }

    private fun linked(machine: Machine, link: OutputStream) {
        links[machine.id] = link
        if (!looking) ask(machine.id, askToRest(true))
        view?.takeIf { terminal?.machine == machine.id }?.let { ask(machine.id, it) }
        open?.takeIf { it.machine == machine.id }?.let { ask(it.machine, askToOpen(it.agent)) }
    }

    suspend fun meet(machine: Machine) = withContext(Dispatchers.IO) { com.leshy.app.meet(machine) }

    suspend fun introduce(machine: Machine, password: String) {
        val known = withContext(Dispatchers.IO) { introduce(machine, password, Key.mine) }
        machines = machines.filter { it.id != machine.id } + known
        save()
    }

    fun forget(machine: Machine) {
        machines = machines - machine
        seen.remove(machine.id)
        told.keys.filter { it.machine == machine.id }.forEach(notices::clear)
        told = told.filterKeys { it.machine != machine.id }
        kept.edit().remove(machine.id).apply()
        save()
    }

    private fun save() = kept.edit().putString("machines", writeMachines(machines)).apply()

    suspend fun watch() = watching.withLock {
        snapshotFlow { machines }.collectLatest(::watch)
    }

    private suspend fun watch(machines: List<Machine>): Unit = coroutineScope {
        val changed = machines.map { Channel<Unit>(Channel.CONFLATED) }
        this@Home.changed = changed
        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                look()
                changed.forEach { it.trySend(Unit) }
            }

            override fun onLost(network: Network) = look()
            override fun onCapabilitiesChanged(network: Network, now: NetworkCapabilities) = look()

            private fun look() {
                val now = networks.allNetworks.any {
                    networks.getNetworkCapabilities(it)?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == true
                }
                scope.launch {
                    if (now != vpn) changed.forEach { it.trySend(Unit) }
                    vpn = now
                }
            }
        }
        val any = NetworkRequest.Builder().removeCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN).build()
        networks.registerNetworkCallback(any, callback)
        machines.zip(changed).forEach { (machine, change) -> launch { keepFollowing(machine, change) } }
        try {
            awaitCancellation()
        } finally {
            networks.unregisterNetworkCallback(callback)
        }
    }

    private suspend fun keepFollowing(machine: Machine, changed: Channel<Unit>) {
        var pause = SOONEST
        while (true) {
            val problem = followOnce(machine) { pause = SOONEST }
            val last = seen[machine.id]?.agents.orEmpty()
            seen[machine.id] = Seen(last, here = false, problem = problem)
            tried = true
            tell()
            val woken = withTimeoutOrNull(pause) { changed.receive() } != null
            pause = if (woken) SOONEST else (pause * 2).coerceAtMost(if (looking) LATEST else LATEST_AT_REST)
        }
    }

    private suspend fun followOnce(machine: Machine, arrived: () -> Unit): String? = coroutineScope {
        val open = ConcurrentHashMap.newKeySet<Connection>()
        val closer = launch {
            try {
                awaitCancellation()
            } finally {
                open.forEach { Thread(it::close).start() }
            }
        }
        try {
            withContext(Dispatchers.IO) {
                runInterruptible {
                    val link = { link: OutputStream -> scope.launch { linked(machine, link) }; Unit }
                    follow(machine, Key.mine, { open.add(it) }, link, ::tooQuiet) { heard ->
                        scope.launch {
                            arrived()
                            take(machine, heard)
                        }
                    }
                }
            }
            null
        } catch (e: Refused) {
            e.message
        } catch (e: IOException) {
            null
        } catch (e: JSONException) {
            null
        } finally {
            links.remove(machine.id)
            dropped(machine.id)
            closer.cancel()
        }
    }

    private fun keep(machine: Machine, agents: List<Agent>) =
        kept.edit().putString(machine.id, writeAgents(agents)).apply()
}
