package com.leshy.app

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.LinkAnnotation
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextLinkStyles
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.withLink
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay

private const val PROMPT = "❯"
private const val TURNS = "⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"

@Composable
fun ColumnScope.Talking(home: Home, row: com.leshy.app.Row) {
    val turns = home.talk.orEmpty().asReversed()
    LazyColumn(
        Modifier.weight(1f).fillMaxWidth(),
        reverseLayout = true,
        contentPadding = PaddingValues(bottom = 16.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp, Alignment.Top),
    ) {
        if (!row.away && home.box == null && row.agent.standing == Standing.Working) item { Turning() }
        items(turns) { SelectionContainer { if (it.mine) Mine(it.text) else Theirs(it.text) } }
    }
    val asking = home.box
    if (row.away) {
        Words("$AWAY can't reach ${row.machine}", Modifier.padding(vertical = 16.dp), Dim)
    } else if (!row.agent.answers) {
        Words("To reply from here, run leshy's install.sh on ${row.machine}", Modifier.padding(vertical = 16.dp), Dim)
    } else if (asking != null) {
        key(asking.ask) { Asked(home, asking) }
    } else {
        Replying(home, row.agent)
    }
}

@Composable
private fun Replying(home: Home, agent: Agent) {
    val draft = home.draft
    home.unsent?.let { Words(it, Modifier.padding(vertical = 12.dp), Alert, small = true) }
    agent.suggests?.takeIf { draft.isEmpty() && !home.sending && agent.standing != Standing.Working }?.let { suggested ->
        Words(
            suggested,
            Modifier.fillMaxWidth().tappable("use this reply") { home.draft = suggested }.padding(start = 25.dp, top = 13.dp, bottom = 13.dp),
            Dim,
        )
    }
    val ready = draft.isNotBlank() && !home.sending
    Row(
        Modifier.fillMaxWidth().drawBehind { drawLine(Line, Offset.Zero, Offset(size.width, 0f), 1.dp.toPx()) },
        Arrangement.spacedBy(16.dp),
        Alignment.Bottom,
    ) {
        Words(PROMPT, Modifier.padding(top = 15.dp, bottom = 15.dp), Alert)
        BasicTextField(
            draft, { home.draft = it },
            Modifier.weight(1f).padding(vertical = 15.dp),
            enabled = !home.sending,
            textStyle = text(if (home.sending) Dim else Foreground),
            maxLines = 6,
            cursorBrush = SolidColor(Alert),
            keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Sentences),
            decorationBox = { field ->
                Box {
                    if (draft.isEmpty()) Words("reply", color = Dim)
                    field()
                }
            },
        )
        Words(
            if (home.sending) "sending" else "send",
            Modifier.tappable("send", ready) { home.reply() }.padding(vertical = 15.dp, horizontal = 4.dp),
            if (ready) Foreground else Dim,
            bold = true,
        )
    }
}

@Composable
private fun Turning() {
    val still = still()
    var at by remember { mutableIntStateOf(0) }
    LaunchedEffect(still) {
        while (!still) {
            delay(80)
            at = (at + 1) % TURNS.length
        }
    }
    Words(TURNS[at].toString(), Modifier.semantics { contentDescription = "working" }, Claude)
}

@Composable
private fun Mine(said: String) = Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(9.dp)) {
    Words(PROMPT, color = Dim)
    Words(said, color = Dim)
}

@Composable
private fun Theirs(said: String) {
    val blocks = remember(said) { blocks(said) }
    Column(Modifier.fillMaxWidth()) {
        blocks.forEachIndexed { index, block ->
            val close = when (block.kind) {
                Kind.Cell -> true
                Kind.Item -> blocks.getOrNull(index - 1)?.kind in listOf(Kind.Item, Kind.Heading)
                else -> false
            }
            val above = if (index == 0) 0.dp else if (close) 4.dp else 14.dp
            when (block.kind) {
                Kind.Words -> Inked(block.text, Modifier.padding(top = above))
                Kind.Heading -> Words(block.text.replace("`", ""), Modifier.padding(top = above), bold = true)
                Kind.Item, Kind.Cell -> Row(Modifier.padding(top = above, start = (block.depth * 18).dp), Arrangement.spacedBy(9.dp)) {
                    Words(block.mark, color = Dim)
                    Inked(block.text, Modifier)
                }
                Kind.Code -> Box(Modifier.padding(top = above).heightIn(min = 22.dp).horizontalScroll(rememberScrollState())) {
                    Words(block.text, color = Code)
                }
            }
        }
    }
}

@Composable
private fun Inked(words: String, modifier: Modifier) {
    val inked = remember(words) {
        buildAnnotatedString {
            for (bit in bits(words)) {
                when (bit.ink) {
                    Ink.Plain -> append(bit.text)
                    Ink.Strong -> withStyle(SpanStyle(fontWeight = FontWeight.Bold)) { append(bit.text) }
                    Ink.Code -> withStyle(SpanStyle(Code)) { append(bit.text) }
                    Ink.Link -> {
                        val under = TextLinkStyles(SpanStyle(textDecoration = TextDecoration.Underline))
                        withLink(LinkAnnotation.Url(bit.link!!, under)) { append(bit.text) }
                    }
                }
            }
        }
    }
    Words(inked, modifier, lines = Int.MAX_VALUE)
}
