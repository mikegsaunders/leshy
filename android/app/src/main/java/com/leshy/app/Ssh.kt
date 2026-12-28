package com.leshy.app

import android.os.SystemClock
import android.util.Base64
import com.trilead.ssh2.ChannelCondition
import com.trilead.ssh2.Connection
import com.trilead.ssh2.ServerHostKeyVerifier
import com.trilead.ssh2.Session
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.OutputStream
import java.security.MessageDigest

private const val PATIENCE = 8_000
private const val GLANCE = 5_000L
private const val ANYTHING = ChannelCondition.STDOUT_DATA or ChannelCondition.EOF or ChannelCondition.CLOSED

class Refused(message: String) : IOException(message)

class Lines(private val heard: (String) -> Unit) {
    private val partial = ByteArrayOutputStream()

    fun add(bytes: ByteArray, length: Int) {
        var from = 0
        for (at in 0 until length) {
            if (bytes[at] != '\n'.code.toByte()) continue
            partial.write(bytes, from, at - from)
            val line = partial.toByteArray().decodeToString()
            partial.reset()
            from = at + 1
            heard(line)
        }
        partial.write(bytes, from, length - from)
    }
}

private fun reach(machine: Machine): Pair<Connection, String> {
    var found = ""
    val connection = Connection(machine.address, machine.port)
    val known = ServerHostKeyVerifier { _, _, kind, key ->
        found = "$kind ${Base64.encodeToString(key, Base64.NO_WRAP)}"
        machine.hostKey == null || machine.hostKey == found
    }
    try {
        connection.connect(known, PATIENCE, PATIENCE)
    } catch (e: IOException) {
        connection.close()
        if (machine.hostKey != null && found.isNotEmpty() && found != machine.hostKey) {
            throw Refused("${machine.name} isn't the machine you added. Its key has changed.")
        }
        throw e
    }
    return connection to found
}

private fun Session.finish(): Int? {
    waitForCondition(ChannelCondition.EXIT_STATUS, PATIENCE.toLong())
    return exitStatus
}

fun meet(machine: Machine): Machine {
    val (connection, hostKey) = reach(machine)
    connection.close()
    return machine.copy(hostKey = hostKey)
}

fun keyKind(hostKey: String) = when {
    hostKey.startsWith("ssh-ed25519") -> "ed25519"
    hostKey.startsWith("ecdsa") -> "ecdsa"
    else -> "rsa"
}

fun fingerprint(hostKey: String): String {
    val key = Base64.decode(hostKey.substringAfter(' '), Base64.NO_WRAP)
    val digest = MessageDigest.getInstance("SHA-256").digest(key)
    return "SHA256:" + Base64.encodeToString(digest, Base64.NO_WRAP or Base64.NO_PADDING)
}

fun introduce(machine: Machine, password: String, key: Key): Machine {
    val (connection, hostKey) = reach(machine)
    connection.use {
        if (!connection.authenticateWithPassword(machine.user, password)) {
            throw Refused("${machine.name} didn't accept that password.")
        }
        val keys = "~/.ssh/authorized_keys"
        val session = connection.openSession()
        session.execCommand(
            "test -x ~/.local/bin/leshy || exit 3; umask 077; mkdir -p ~/.ssh; touch $keys; " +
                "grep -qxF '${key.line}' $keys && exit 0; " +
                "test -z \"$(tail -c1 $keys)\" || echo >> $keys; echo '${key.line}' >> $keys",
        )
        when (session.finish()) {
            0 -> Unit
            3 -> throw Refused("leshy isn't on ${machine.name} yet. Run leshy's install.sh there, then try again.")
            else -> throw Refused("${machine.name} couldn't save this phone's key.")
        }
    }
    return machine.copy(hostKey = hostKey)
}

fun follow(
    machine: Machine,
    key: Key,
    opened: (Connection) -> Unit,
    linked: (OutputStream) -> Unit,
    tooQuiet: (Long) -> Boolean,
    heard: (Heard) -> Unit,
) {
    val (connection, _) = reach(machine)
    opened(connection)
    connection.use {
        if (!connection.authenticateWithPublicKey(machine.user, key.signer)) {
            throw Refused("${machine.name} no longer knows this phone. Add it again.")
        }
        val session = connection.openSession()
        session.execCommand("leshy phone")
        linked(session.stdin)
        val lines = Lines { line -> if (line.isNotEmpty()) heard(hear(line)) }
        val some = ByteArray(16 * 1024)
        while (true) {
            val since = SystemClock.elapsedRealtime()
            while (session.stdout.available() <= 0) {
                val now = session.waitForCondition(ANYTHING, GLANCE)
                if (now and ChannelCondition.TIMEOUT == 0) break
                if (tooQuiet(since)) throw IOException("silent")
            }
            val length = session.stdout.read(some)
            if (length < 0) break
            lines.add(some, length)
        }
        if ((session.finish() ?: 0) != 0) {
            throw Refused("${machine.name} needs a newer leshy. Run leshy's install.sh there.")
        }
    }
}
