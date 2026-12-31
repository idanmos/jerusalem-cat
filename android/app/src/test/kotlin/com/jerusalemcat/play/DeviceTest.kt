package com.jerusalemcat.play

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Plan step 4.5: keyboard and controller, as Device.swift has them. */
class DeviceTest {
    private fun playing(): Triple<Hands, Device, MutableList<Device.Go>> {
        val hands = Hands()
        val device = Device(hands)
        val went = mutableListOf<Device.Go>()
        device.onGo = { went.add(it) }
        return Triple(hands, device, went)
    }

    @Test
    fun keysLeadTheCatAndJump() {
        val (hands, device, _) = playing()
        device.playing = { true }
        device.press(1, Device.Key.right, Device.From.keyboard, true)
        device.press(2, Device.Key.up, Device.From.keyboard, true)
        // Right and ahead together, never longer than 1.
        assertEquals(0.7071f, hands.device.stick.x, 0.001f)
        assertEquals(-0.7071f, hands.device.stick.y, 0.001f)
        device.press(3, Device.Key.jump, Device.From.keyboard, true)
        assertTrue(hands.jumping)
        assertTrue("the shortest press counts", hands.takePress())
        device.press(3, Device.Key.jump, Device.From.keyboard, false)
        assertFalse(hands.jumping)
        // A finger letting go never lets go of the keyboard.
        hands.finger.jump = true
        hands.finger.jump = false
        assertEquals(0.7071f, hands.stick.x, 0.001f)
        device.forget(Device.From.keyboard)
        assertEquals(V2.zero, hands.device.stick)
    }

    @Test
    fun inStrokesKeysAreStrokesAndDownIsBrake() {
        val (hands, device, _) = playing()
        device.playing = { true }
        device.strokes = true
        device.press(1, Device.Key.left, Device.From.keyboard, true)
        assertEquals(listOf(V2(-1f, 0f)), hands.takeStrokes())
        assertEquals(V2.zero, hands.device.stick)
        device.press(2, Device.Key.down, Device.From.keyboard, true)
        assertTrue(hands.down)
        device.press(3, Device.Key.up, Device.From.keyboard, true)
        assertTrue(hands.jumping)
        assertTrue(hands.takePress())
    }

    @Test
    fun inAMenuKeysChooseAndHebrewMirrors() {
        val (_, device, went) = playing()
        device.press(1, Device.Key.right, Device.From.keyboard, true)
        device.press(1, Device.Key.right, Device.From.keyboard, false)
        device.press(2, Device.Key.jump, Device.From.keyboard, true)
        device.press(2, Device.Key.jump, Device.From.keyboard, false)
        device.mirrored = true
        device.press(3, Device.Key.right, Device.From.keyboard, true)
        device.press(3, Device.Key.right, Device.From.keyboard, false)
        device.press(4, Device.Key.second, Device.From.controller, true)
        assertEquals(
            listOf(Device.Go.on, Device.Go.choose, Device.Go.back, Device.Go.leave),
            went,
        )
    }

    @Test
    fun theStickHasAQuietMiddleAndStepsHaveHysteresis() {
        val (hands, device, _) = playing()
        device.playing = { true }
        device.lean(V2(0.1f, 0f)) // inside the dead middle
        assertEquals(V2.zero, hands.device.stick)
        device.lean(V2(1f, 0f))
        assertEquals(1f, hands.device.stick.x, 0.001f)
        device.lean(V2(0f, 0f))
        assertEquals(V2.zero, hands.device.stick)

        // In a menu the same stick is four keys: far to step, less far to stay.
        val (_, menu, went) = playing()
        menu.lean(V2(0.5f, 0f))
        assertTrue(went.isEmpty())
        menu.lean(V2(0.7f, 0f))
        menu.lean(V2(0.5f, 0f)) // still held, no second step
        menu.lean(V2(0.2f, 0f))
        menu.lean(V2(0.7f, 0f))
        assertEquals(listOf(Device.Go.on, Device.Go.on), went)
    }

    @Test
    fun actPauseAndViewAreToldOncePerPress() {
        val (_, device, _) = playing()
        device.playing = { true }
        var acts = 0; var pauses = 0; var views = 0
        device.onAct = { acts += 1 }
        device.onPause = { pauses += 1 }
        device.onView = { views += 1 }
        device.press(1, Device.Key.act, Device.From.controller, true)
        device.press(1, Device.Key.act, Device.From.controller, true) // a repeat is not a press
        device.press(2, Device.Key.pause, Device.From.controller, true)
        device.press(3, Device.Key.view, Device.From.controller, true)
        assertEquals(1, acts)
        assertEquals(1, pauses)
        assertEquals(1, views)
        assertEquals(Device.From.controller, device.now)
        device.touched()
        assertEquals(null, device.now)
    }
}
