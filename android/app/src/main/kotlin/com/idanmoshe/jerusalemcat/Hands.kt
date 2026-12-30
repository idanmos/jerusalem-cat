package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.V2

/** What the fingers ask for. A press waits here until a step of the game takes it. */
class Hands {
    var stick = V2.zero
    var jumping = false
    private var pressed = false

    fun press() { jumping = true; pressed = true }
    fun takePress() = pressed.also { pressed = false }
    fun letGo() { stick = V2.zero; jumping = false; pressed = false }
}
