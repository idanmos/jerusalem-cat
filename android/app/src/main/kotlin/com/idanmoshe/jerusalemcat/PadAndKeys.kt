package com.idanmoshe.jerusalemcat

import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import com.jerusalemcat.play.Device
import com.jerusalemcat.play.Hands
import com.jerusalemcat.play.V2

/**
 * Brings a game controller and a keyboard to Device (plan step 4.5), as
 * PadAndKeys.swift does. The activity hands it every key and every stick
 * movement; what it does not know, it does not take.
 *
 * The keys are the browser game's, as in Device.swift: arrows or WASD,
 * space or enter jumps, E or M acts, escape or P pauses, C changes the view.
 * On a controller: the left stick or the cross leads, the right stick turns
 * the view, A jumps, B is the second button, X acts, Y changes the view,
 * start pauses. Android's back button pauses too, and leaves a menu.
 */
class PadAndKeys(hands: Hands) {
    val device = Device(hands)

    /** What is in the player's hand, or null for a finger. The touch controls hide then. */
    val used: Device.From? get() = device.now
    val inUse: Boolean get() = used != null

    /** A finger is on the screen again. */
    fun touched() = device.touched()

    fun letGo() {
        device.forget(Device.From.keyboard)
        device.forget(Device.From.controller)
    }

    /** True if the game took the key, so the system does not beep or go back. */
    fun key(event: KeyEvent): Boolean {
        if (event.repeatCount > 0) return keys.containsKey(event.keyCode)
        val key = keys[event.keyCode] ?: return false
        val from = if (event.source and InputDevice.SOURCE_GAMEPAD != 0 ||
            event.source and InputDevice.SOURCE_JOYSTICK != 0
        ) Device.From.controller else Device.From.keyboard
        // A button is known by its code and where it came from, so that a
        // keyboard's A and a controller's cross can be held together.
        val code = event.keyCode * 2 + if (from == Device.From.controller) 1 else 0
        when (event.action) {
            KeyEvent.ACTION_DOWN -> device.press(code, key, from, true)
            KeyEvent.ACTION_UP -> device.press(code, key, from, false)
            else -> return false
        }
        return true
    }

    /** The sticks and the cross of a controller. True if it was one. */
    fun motion(event: MotionEvent): Boolean {
        if (event.source and InputDevice.SOURCE_JOYSTICK == 0 &&
            event.source and InputDevice.SOURCE_GAMEPAD == 0
        ) return false
        if (event.actionMasked != MotionEvent.ACTION_MOVE) return false
        fun axis(which: Int): Float {
            val range = event.device?.getMotionRange(which, event.source)
            val value = event.getAxisValue(which)
            // Inside the stick's own quiet middle, as the device itself reports it.
            return if (range != null && kotlin.math.abs(value) < range.flat) 0f else value
        }
        device.lean(V2(axis(MotionEvent.AXIS_X), axis(MotionEvent.AXIS_Y)))
        // The right stick is Z/RZ on most controllers, RX/RY on some.
        val turnX = axis(MotionEvent.AXIS_Z).takeIf { it != 0f } ?: axis(MotionEvent.AXIS_RX)
        val turnY = axis(MotionEvent.AXIS_RZ).takeIf { it != 0f } ?: axis(MotionEvent.AXIS_RY)
        device.turn(V2(turnX, turnY))
        // The cross of many controllers is a hat, not four buttons.
        val hatX = axis(MotionEvent.AXIS_HAT_X)
        val hatY = axis(MotionEvent.AXIS_HAT_Y)
        device.press(HAT_LEFT, Device.Key.left, Device.From.controller, hatX < -0.5f)
        device.press(HAT_RIGHT, Device.Key.right, Device.From.controller, hatX > 0.5f)
        device.press(HAT_UP, Device.Key.up, Device.From.controller, hatY < -0.5f)
        device.press(HAT_DOWN, Device.Key.down, Device.From.controller, hatY > 0.5f)
        return true
    }

    private companion object {
        // Button numbers of Device that no key code can reach.
        const val HAT_LEFT = -11
        const val HAT_RIGHT = -12
        const val HAT_UP = -13
        const val HAT_DOWN = -14

        val keys: Map<Int, Device.Key> = mapOf(
            KeyEvent.KEYCODE_DPAD_LEFT to Device.Key.left,
            KeyEvent.KEYCODE_A to Device.Key.left,
            KeyEvent.KEYCODE_DPAD_RIGHT to Device.Key.right,
            KeyEvent.KEYCODE_D to Device.Key.right,
            KeyEvent.KEYCODE_DPAD_UP to Device.Key.up,
            KeyEvent.KEYCODE_W to Device.Key.up,
            KeyEvent.KEYCODE_DPAD_DOWN to Device.Key.down,
            KeyEvent.KEYCODE_S to Device.Key.down,
            KeyEvent.KEYCODE_SPACE to Device.Key.jump,
            KeyEvent.KEYCODE_ENTER to Device.Key.jump,
            KeyEvent.KEYCODE_NUMPAD_ENTER to Device.Key.jump,
            KeyEvent.KEYCODE_BUTTON_A to Device.Key.jump,
            KeyEvent.KEYCODE_BUTTON_B to Device.Key.second,
            KeyEvent.KEYCODE_E to Device.Key.act,
            KeyEvent.KEYCODE_M to Device.Key.act,
            KeyEvent.KEYCODE_BUTTON_X to Device.Key.act,
            KeyEvent.KEYCODE_ESCAPE to Device.Key.pause,
            KeyEvent.KEYCODE_P to Device.Key.pause,
            KeyEvent.KEYCODE_BUTTON_START to Device.Key.pause,
            KeyEvent.KEYCODE_BACK to Device.Key.pause,
            KeyEvent.KEYCODE_C to Device.Key.view,
            KeyEvent.KEYCODE_BUTTON_Y to Device.Key.view,
        )
    }
}
