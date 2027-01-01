package com.leshy.app

import android.Manifest
import android.content.Intent
import android.graphics.Color.TRANSPARENT
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
import java.io.IOException
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

private const val STEP = 140L
private const val PATCH = 3
private const val REST = 6
private const val NONE_READY = "None of your machines can start one just now."

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val dark = SystemBarStyle.dark(TRANSPARENT)
        enableEdgeToEdge(dark, dark)
        setContent { App(home) }
        if (savedInstanceState == null) intent.place()?.let(home::open)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.place()?.let(home::open)
    }
}

@Composable
private fun App(home: Home) {
    var adding by rememberSaveable { mutableStateOf(home.machines.isEmpty()) }
    var choosing by rememberSaveable { mutableStateOf(false) }
    var beginning by rememberSaveable { mutableStateOf(false) }
    var chosen by rememberSaveable { mutableStateOf<String?>(null) }
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    val context = LocalContext.current
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { context.stayConnected() }
    LaunchedEffect(home.machines) {
        if (Build.VERSION.SDK_INT >= 33 && home.machines.isNotEmpty() && !home.notices.allowed) {
            permission.launch(Manifest.permission.POST_NOTIFICATIONS)
        }
        lifecycle.repeatOnLifecycle(Lifecycle.State.STARTED) {
            context.stayConnected()
            home.look(true)
            try {
                home.watch()
            } finally {
                home.look(false)
            }
        }
    }
    BackHandler(beginning) { beginning = false }
    BackHandler(adding && home.machines.isNotEmpty()) { adding = false }
    LaunchedEffect(home.open) {
        if (home.open != null) {
            beginning = false
            choosing = false
        }
    }
    BackHandler(home.open != null) { home.close() }
    BackHandler(home.terminal != null) { home.closeTerminal() }
    LaunchedEffect(home.terminal) {
        if (home.terminal != null) {
            beginning = false
            choosing = false
        }
    }
    val open = home.rows.find { it.place == home.open }
    LaunchedEffect(home.open, open == null) { if (open == null) home.close() }
    home.terminal?.let { place ->
        val row = (home.shells + home.rows).find { it.place == place }
        val machine = home.machines.find { it.id == place.machine }?.name.orEmpty()
        Column(
            Modifier.fillMaxSize().background(Background).systemBarsPadding().imePadding().padding(start = 10.dp, end = 10.dp, top = 12.dp),
        ) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                Logo {
                    home.closeTerminal()
                    home.close()
                }
                Words(row?.agent?.name.orEmpty(), Modifier.weight(1f), Dim, lines = 1)
                Words(machine, color = Dim, small = true)
            }
            Spacer(Modifier.height(8.dp))
            Terminal(home, place, home.seen[place.machine]?.here == true, machine)
        }
        return
    }
    if (open != null) {
        Column(
            Modifier.fillMaxSize().background(Background).systemBarsPadding().imePadding().padding(horizontal = 20.dp, vertical = 12.dp),
        ) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Logo { home.close() }
                Named(open, Modifier.weight(1f)) { Name(open, it) }
                if (home.terminals(open.place.machine)) {
                    Words(TERMINAL, Modifier.tappable("terminal") { home.openTerminal(open.place) }.padding(start = 16.dp, end = 4.dp, top = 13.dp, bottom = 13.dp), Dim)
                }
            }
            Spacer(Modifier.height(16.dp))
            Talking(home, open)
        }
        return
    }
    val atHome = !adding && !beginning
    Column(
        Modifier.fillMaxSize().background(Background)
            .pointerInput(atHome) { if (atHome) detectTapGestures(onDoubleTap = { choosing = true }) }
            .systemBarsPadding().imePadding().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp, vertical = 12.dp),
    ) {
        Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween, Alignment.CenterVertically) {
            Logo {
                adding = home.machines.isEmpty()
                beginning = false
            }
        }
        Spacer(Modifier.height(16.dp))
        when {
            adding -> Machines(home) { adding = false }
            beginning -> Beginning(home, chosen) { chosen = it }
            else -> Everything(home)
        }
    }
    if (atHome) Plus { choosing = true }
    Sheet(choosing && atHome, { choosing = false }) {
        Starting(
            home, chosen, { chosen = it },
            agent = {
                choosing = false
                beginning = true
            },
            machines = {
                choosing = false
                adding = true
            },
        )
    }
    (home.rows + home.shells).find { it.place == home.toEnd }?.let { Ending(home, it) }
}

@Composable
private fun Everything(home: Home) {
    val context = LocalContext.current
    home.tailscale?.let { tailscale ->
        Action("turn Tailscale on") { context.startActivity(tailscale) }
        Spacer(Modifier.height(20.dp))
    }
    home.problems.forEach { Words(it, Modifier.padding(vertical = 12.dp), Alert) }
    val (wanting, others) = home.rows.partition { !it.away && it.agent.standing == Standing.Wants }
    wanting.forEach { Wanting(it, { home.askAboutEnding(it.place) }) { home.open(it.place) } }
    if (wanting.isNotEmpty()) Spacer(Modifier.height(20.dp))
    others.forEach { Other(it, { home.askAboutEnding(it.place) }) { home.open(it.place) } }
    if (home.shells.isNotEmpty()) Spacer(Modifier.height(20.dp))
    home.shells.forEach { shell -> Shell(shell, { home.askAboutEnding(shell.place) }) { home.openTerminal(shell.place) } }
    if (home.tried && home.rows.isEmpty() && home.shells.isEmpty() && home.problems.isEmpty() && home.tailscale == null) {
        Words("Nothing is running. Tap + to start something.", color = Dim)
    }
    Spacer(Modifier.height(96.dp))
}

@Composable
private fun Wanting(row: com.leshy.app.Row, hold: () -> Unit, open: () -> Unit) = Column(
    Modifier.fillMaxWidth().holdable(hold, open).padding(vertical = 14.dp),
    Arrangement.spacedBy(4.dp),
) {
    Named(row) { Name(row, it) }
    row.agent.command?.let { Words(it, bold = true, lines = 3) }
    row.agent.said?.let { Words(it, lines = 3) }
}

@Composable
private fun Other(row: com.leshy.app.Row, hold: () -> Unit, open: () -> Unit) =
    Named(row, Modifier.holdable(hold, open).heightIn(min = 48.dp)) { Name(row, it) }

@Composable
private fun Shell(row: com.leshy.app.Row, hold: () -> Unit, open: () -> Unit) =
    Named(row, Modifier.holdable(hold, open).heightIn(min = 48.dp)) {
        Words(listOfNotNull("$TERMINAL ${row.agent.name}", row.agent.said).joinToString("  "), it, Dim, lines = 1)
    }

@Composable
private fun Name(row: com.leshy.app.Row, modifier: Modifier) = when {
    row.away || row.agent.standing == Standing.Quiet -> Words("• ${row.agent.name}", modifier, Dim, lines = 1)
    row.agent.standing == Standing.Working -> Working(row.agent.name, modifier)
    else -> Words(row.agent.name, modifier, Alert, bold = true, lines = 1)
}

@Composable
private fun Named(row: com.leshy.app.Row, modifier: Modifier = Modifier, name: @Composable (Modifier) -> Unit) =
    Row(modifier.fillMaxWidth(), Arrangement.spacedBy(16.dp), Alignment.CenterVertically) {
        name(Modifier.weight(1f))
        if (row.away) Words(AWAY, color = Alert)
        Words(row.machine, color = Dim, small = true)
    }

@Composable
fun Working(name: String, modifier: Modifier, dot: Boolean = true) {
    val still = still()
    var at by remember { mutableIntStateOf(-PATCH) }
    LaunchedEffect(name, still) {
        while (!still) {
            delay(STEP)
            at = if (at >= name.length + REST) -PATCH else at + 1
        }
    }
    val words = buildAnnotatedString {
        if (dot) withStyle(SpanStyle(Dim)) { append("• ") }
        name.forEachIndexed { index, letter ->
            val lit = still || index in at until at + PATCH
            withStyle(SpanStyle(if (lit) Bright else Dim)) { append(letter) }
        }
    }
    Words(words, modifier)
}

private fun Home.beginner(chosen: String?) = beginners.find { it.id == chosen } ?: lastBegunOn

@Composable
private fun Chips(home: Home, on: Machine?, modifier: Modifier, pick: (String) -> Unit) =
    Row(modifier.horizontalScroll(rememberScrollState()), Arrangement.spacedBy(24.dp)) {
        home.beginners.forEach { machine ->
            val picked = machine == on
            Words(
                machine.name,
                Modifier.tappable("on ${machine.name}", !home.beginning && !home.openingShell) { pick(machine.id) }
                    .semantics { selected = picked }.padding(vertical = 13.dp),
                if (picked) Bright else Dim,
                bold = picked,
            )
        }
    }

@Composable
private fun Plus(act: () -> Unit) = Box(Modifier.fillMaxSize().systemBarsPadding().padding(20.dp), Alignment.BottomEnd) {
    Box(
        Modifier.size(64.dp).clip(CircleShape).background(Raised).border(1.dp, Line, CircleShape)
            .tappable("start something new", act = act).drawBehind {
                val (arm, thick) = 11.dp.toPx() to 2.dp.toPx()
                drawLine(Foreground, center - Offset(arm, 0f), center + Offset(arm, 0f), thick)
                drawLine(Foreground, center - Offset(0f, arm), center + Offset(0f, arm), thick)
            },
    )
}

@Composable
private fun Sheet(shown: Boolean, close: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    val quick = if (still()) 0 else 180
    BackHandler(shown, close)
    AnimatedVisibility(shown, enter = fadeIn(tween(quick)), exit = fadeOut(tween(quick))) {
        Box(Modifier.fillMaxSize().background(Shade).tappable("close the menu", act = close))
    }
    Box(Modifier.fillMaxSize(), Alignment.BottomCenter) {
        AnimatedVisibility(shown, enter = slideInVertically(tween(quick)) { it }, exit = slideOutVertically(tween(quick)) { it }) {
            Column(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(topStart = 16.dp, topEnd = 16.dp)).background(Raised)
                    .pointerInput(Unit) { detectTapGestures {} }.navigationBarsPadding().padding(horizontal = 20.dp, vertical = 12.dp),
                content = content,
            )
        }
    }
}

@Composable
private fun Starting(home: Home, chosen: String?, pick: (String) -> Unit, agent: () -> Unit, machines: () -> Unit) {
    val on = home.beginner(chosen)
    LaunchedEffect(Unit) { home.forgetProblem() }
    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(16.dp), Alignment.CenterVertically) {
        Chips(home, on, Modifier.weight(1f), pick)
        Words("machines", Modifier.tappable("add or remove machines", act = machines).padding(vertical = 13.dp), Dim, small = true)
    }
    home.notStarted?.let { Words(it, Modifier.padding(vertical = 8.dp), Alert) }
    if (on == null) {
        Words(if (home.tried) NONE_READY else "looking for your machines", Modifier.padding(vertical = 13.dp), Dim)
        return
    }
    Offer("agent", "in a new project on ${on.name}", act = agent)
    if (home.terminals(on.id)) {
        Offer(if (home.openingShell) "opening…" else "terminal", "a shell on ${on.name}", !home.openingShell) { home.openShell(on) }
    }
}

@Composable
private fun Beginning(home: Home, chosen: String?, pick: (String) -> Unit) {
    var name by rememberSaveable { mutableStateOf("") }
    var prompt by rememberSaveable { mutableStateOf("") }
    val on = home.beginner(chosen)
    val ready = on != null && isProjectName(name) && prompt.isNotBlank() && !home.beginning
    LaunchedEffect(Unit) { home.forgetProblem() }

    Words("New agent", bold = true)
    Chips(home, on, Modifier.fillMaxWidth(), pick)
    if (on == null) {
        Words(if (home.tried) NONE_READY else "looking for your machines", Modifier.padding(vertical = 13.dp), Dim)
        return
    }
    Spacer(Modifier.height(12.dp))
    Field("its project, a new folder in ~/dev", name, false, ImeAction.Next, Modifier, {}) { name = asProjectName(it) }
    Spacer(Modifier.height(20.dp))
    Field("what to ask it first", prompt, false, ImeAction.Default, Modifier, {}, lines = 8) { prompt = it }
    Spacer(Modifier.height(28.dp))
    home.notStarted?.let { Words(it, Modifier.padding(bottom = 20.dp), Alert) }
    Action(if (home.beginning) "starting…" else "start", ready) { home.begin(on, name, prompt) }
}

@Composable
private fun Offer(name: String, about: String, enabled: Boolean = true, act: () -> Unit) = Column(
    Modifier.fillMaxWidth().tappable(name, enabled, act = act).padding(vertical = 14.dp),
    Arrangement.spacedBy(4.dp),
) {
    Words(name, color = Bright, bold = true)
    Words(about, color = Dim, small = true)
}

@Composable
private fun Machines(home: Home, done: () -> Unit) {
    var typed by rememberSaveable { mutableStateOf("") }
    var called by rememberSaveable { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    var problem by remember { mutableStateOf<String?>(null) }
    var busy by remember { mutableStateOf(false) }
    var met by remember { mutableStateOf<Machine?>(null) }
    val scope = rememberCoroutineScope()
    val asked = readMachine(typed)?.copy(called = called.trim().ifEmpty { null })
    val machine = met?.takeIf { asked != null && it.id == asked.id }?.let { asked?.copy(hostKey = it.hostKey) } ?: asked
    val add = {
        if (machine != null && password.isNotEmpty() && !busy) {
            busy = true
            problem = null
            scope.launch {
                try {
                    if (machine.hostKey == null) {
                        met = home.meet(machine)
                    } else {
                        home.introduce(machine, password)
                        password = ""
                        done()
                    }
                } catch (e: Refused) {
                    password = ""
                    problem = e.message
                } catch (e: IOException) {
                    problem = "Can't reach ${machine.name}. Is Tailscale on?"
                }
                busy = false
            }
        }
    }
    val first = remember { FocusRequester() }
    val last = remember { FocusRequester() }
    LaunchedEffect(Unit) { if (home.machines.isEmpty()) first.requestFocus() }

    home.machines.forEach { known ->
        Row(Modifier.fillMaxWidth().heightIn(min = 48.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
            Words(if (known.called == null) known.id else "${known.called}  ${known.id}", Modifier.weight(1f))
            Words("remove", Modifier.tappable("remove ${known.name}") { home.forget(known) }.padding(vertical = 13.dp), Dim, small = true)
        }
    }
    if (home.machines.isNotEmpty()) Spacer(Modifier.height(28.dp))
    Words("Add a machine", bold = true)
    home.nearby.forEach { (user, near) ->
        Row(
            Modifier.fillMaxWidth().heightIn(min = 48.dp).tappable("add ${near.name}") {
                typed = "$user@${near.address}"
                last.requestFocus()
            },
            verticalAlignment = Alignment.CenterVertically,
        ) { Words("• ${near.name}", color = Dim) }
    }
    Spacer(Modifier.height(20.dp))
    Field("machine, such as anna@s1", typed, false, ImeAction.Next, Modifier.focusRequester(first), {}) { typed = it }
    Spacer(Modifier.height(20.dp))
    Field("what to call it, if not ${readMachine(typed)?.name ?: "its own name"}", called, false, ImeAction.Next, Modifier, {}) { called = it }
    Spacer(Modifier.height(20.dp))
    Field("its password, needed just this once", password, true, ImeAction.Done, Modifier.focusRequester(last), add) { password = it }
    Spacer(Modifier.height(28.dp))
    problem?.let { Words(it, Modifier.padding(bottom = 20.dp), Alert) }
    machine?.hostKey?.let {
        Words("${machine.name} says its key is", Modifier, Dim, small = true)
        Words(fingerprint(it), Modifier.padding(vertical = 8.dp))
        Words("Add it only if that machine shows the same for: ssh-keygen -lf /etc/ssh/ssh_host_${keyKind(it)}_key.pub", Modifier.padding(bottom = 20.dp), Dim, small = true)
    }
    Action(if (busy) "one moment…" else if (machine?.hostKey == null) "check it" else "it matches, add it", machine != null && password.isNotEmpty() && !busy, act = add)
}

@Composable
private fun Field(
    label: String,
    value: String,
    secret: Boolean,
    ime: ImeAction,
    modifier: Modifier,
    done: () -> Unit,
    lines: Int = 1,
    change: (String) -> Unit,
) = Column {
    Words(label, color = Dim, small = true)
    BasicTextField(
        value, change,
        modifier.fillMaxWidth().drawBehind {
            drawLine(Line, Offset(0f, size.height), Offset(size.width, size.height), 1.dp.toPx())
        }.padding(vertical = 13.dp),
        textStyle = text(),
        singleLine = lines == 1,
        maxLines = lines,
        cursorBrush = SolidColor(Alert),
        visualTransformation = if (secret) PasswordVisualTransformation() else VisualTransformation.None,
        keyboardOptions = KeyboardOptions(
            capitalization = if (lines == 1) KeyboardCapitalization.None else KeyboardCapitalization.Sentences,
            autoCorrectEnabled = lines > 1,
            keyboardType = when {
                secret -> KeyboardType.Password
                lines > 1 -> KeyboardType.Text
                else -> KeyboardType.Email
            },
            imeAction = ime,
        ),
        keyboardActions = KeyboardActions(onDone = { done() }),
    )
}
