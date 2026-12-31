package com.jerusalemcat.play

import kotlin.math.hypot

/**
 * What the player asks for, whatever it is asked with. A finger, and a keyboard or
 * a controller, each keep their own part, so that letting go of one never lets go
 * of the other. Read once a picture by what is on now. Ported from Hands.swift;
 * this replaces the smaller Hands that was in the app package, so the coordinator
 * deletes `com/idanmoshe/jerusalemcat/Hands.kt` when this lands.
 */
class Hands {
    /** stick: right and down, up to 1 long. down: slower on a roof, a dive in the air. */
    data class Held(var stick: V2 = V2.zero, var jump: Boolean = false, var down: Boolean = false)

    var finger = Held()
    var device = Held()
    var byDevice = false // the last one to ask was a keyboard or a controller
    var turning = V2.zero // a stick that turns the view as long as it is held
    private var pressed = false
    private var dragged = V2.zero
    private val strokes = mutableListOf<V2>()

    var stick: V2
        get() {
            val s = finger.stick + device.stick
            val l = hypot(s.x, s.y)
            return if (l > 1f) s / l else s
        }
        // The trial's first code and its tests set the finger's stick by this name.
        set(value) { finger.stick = value }

    var jumping: Boolean
        get() = finger.jump || device.jump
        set(value) { finger.jump = value }

    val down: Boolean get() = finger.down || device.down

    /** A jump was asked for: even the shortest press between two pictures counts. */
    fun press() { pressed = true }

    fun drag(d: V2) { dragged += d }

    fun stroke(d: V2) { strokes.add(d) }

    fun takePress(): Boolean = pressed.also { pressed = false }

    fun takeDrag(dt: Float): V2 = (dragged + turning * (dt * 360f)).also { dragged = V2.zero }

    fun takeStrokes(): List<V2> = strokes.toList().also { strokes.clear() }

    fun letGo() {
        finger = Held()
        device = Held()
        turning = V2.zero
        pressed = false
        dragged = V2.zero
        strokes.clear()
    }
}
