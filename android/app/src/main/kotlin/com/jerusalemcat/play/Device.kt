package com.jerusalemcat.play

import kotlin.math.hypot
import kotlin.math.min

/**
 * A keyboard and a game controller: what is held down now, and what that means.
 * In a game it is for the cat, in a menu for the choice. The keys are those of
 * the browser game. PadAndKeys brings the presses; nothing here is Android's.
 * Ported from Device.swift, line for line where Kotlin allows.
 */
class Device(private val hands: Hands) {
    enum class Key { left, right, up, down, jump, second, act, pause, view } // second: jumps in the game, leaves a menu
    enum class Go { back, on, choose, leave }
    enum class From { keyboard, controller, remote } // the remote of a television; Android has none yet, the word stays for the port

    var playing: () -> Boolean = { false }
    var strokes = false // the cat runs by itself, and keys are strokes
    var mirrored = false // Hebrew: what comes next is on the left
    var onGo: (Go) -> Unit = {}
    var onAct: () -> Unit = {}
    var onPause: () -> Unit = {}
    var onView: () -> Unit = {}
    var onUse: (From) -> Unit = {}
    var now: From? = null // the last one that was touched, until a finger is
        private set

    private data class HeldKey(val key: Key, val from: From)

    // By the number of the button, so that A and the left arrow can be held together.
    private val held = mutableMapOf<Int, HeldKey>()
    private var stick = V2.zero

    /** [code] is any number that belongs to this one button. */
    fun press(code: Int, key: Key, from: From, isDown: Boolean) {
        if (isDown == held.containsKey(code)) return
        if (isDown) held[code] = HeldKey(key, from) else held.remove(code)
        if (isDown) {
            use(from)
            if (playing()) inGame(key) else inMenu(key)
        }
        refresh()
    }

    /** The left stick, or a thumb on the remote, right and down. Where only steps count, it is four keys. */
    fun lean(raw: V2, from: From = From.controller) {
        val l = hypot(raw.x, raw.y)
        val dead = 0.15f
        val steps = strokes || !playing()
        stick = if (l < dead) V2.zero else raw / l * min(1f, (l - dead) / (1f - dead))
        if (stick != V2.zero) use(from)
        val keys = listOf(
            Triple(-1, Key.left, -raw.x),
            Triple(-2, Key.right, raw.x),
            Triple(-3, Key.up, -raw.y),
            Triple(-4, Key.down, raw.y),
        )
        for ((code, key, far) in keys) {
            press(code, key, from, steps && far > (if (held.containsKey(code)) 0.35f else 0.6f))
        }
        refresh()
    }

    /** The right stick turns the view. */
    fun turn(raw: V2) {
        val v = if (hypot(raw.x, raw.y) < 0.15f) V2.zero else raw
        if (v != V2.zero) use(From.controller)
        hands.turning = v
    }

    /** It is gone, or the game is not in front: whatever it held is let go. */
    fun forget(from: From) {
        held.entries.removeAll { it.value.from == from }
        if (from != From.keyboard) {
            stick = V2.zero
            hands.turning = V2.zero
        }
        refresh()
    }

    /** A finger is on the screen again. */
    fun touched() {
        now = null
        hands.byDevice = false
    }

    private fun use(from: From) {
        if (now != from) {
            now = from
            hands.byDevice = true
            onUse(from)
        }
    }

    private fun inGame(key: Key) {
        when (key) {
            Key.jump, Key.second -> hands.press()
            Key.up -> if (strokes) hands.press()
            Key.left -> if (strokes) hands.stroke(V2(-1f, 0f))
            Key.right -> if (strokes) hands.stroke(V2(1f, 0f))
            Key.down -> Unit
            Key.act -> onAct()
            Key.pause -> onPause()
            Key.view -> onView()
        }
    }

    private fun inMenu(key: Key) {
        when (key) {
            Key.left -> onGo(if (mirrored) Go.on else Go.back)
            Key.right -> onGo(if (mirrored) Go.back else Go.on)
            Key.up -> onGo(Go.back)
            Key.down -> onGo(Go.on)
            Key.jump -> onGo(Go.choose)
            Key.second, Key.pause -> onGo(Go.leave)
            Key.act, Key.view -> Unit
        }
    }

    /**
     * What is held, as the hands read it. Public here, unlike the Swift, because
     * [playing] can change under a held key and the app must say so.
     */
    fun refresh() {
        if (!playing()) {
            hands.device = Hands.Held()
            return
        }
        fun has(vararg keys: Key) = held.values.any { it.key in keys }
        fun one(yes: Boolean) = if (yes) 1f else 0f
        val now = Hands.Held()
        now.jump = has(Key.jump, Key.second) || (strokes && has(Key.up))
        now.down = strokes && has(Key.down)
        if (!strokes) {
            val v = stick + V2(one(has(Key.right)) - one(has(Key.left)), one(has(Key.down)) - one(has(Key.up)))
            val l = hypot(v.x, v.y)
            now.stick = if (l > 1f) v / l else v
        }
        hands.device = now
    }
}
