package com.idanmoshe.jerusalemcat

import com.jerusalemcat.play.D3
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** Plan steps 4.6 and 4.7: how loud and which side, and how a tap feels. */
class FeelTest {
    @Test
    fun decibelsBecomeVolumes() {
        assertEquals(1f, Ear.linear(0.0), 0.001f)
        assertEquals(0.5f, Ear.linear(-6.02), 0.01f)
        assertEquals(0.1f, Ear.linear(-20.0), 0.001f)
        assertEquals(0f, Ear.linear(-80.0), 0.001f)
        assertEquals(1f, Ear.linear(3.0), 0.001f) // never louder than full
    }

    @Test
    fun aKittenCanBeFoundByEar() {
        val ear = D3(0.0, 0.0, 0.0)
        val ahead = D3(0.0, 0.0, -1.0) // looking north, x east, z south
        val right = Ear.place(ear, ahead, D3(3.0, 0.0, 0.0), -6.0)
        assertTrue("right $right", right.second > 0.49f && right.first < 0.01f)
        val left = Ear.place(ear, ahead, D3(-3.0, 0.0, 0.0), -6.0)
        assertTrue("left $left", left.first > 0.49f && left.second < 0.01f)
        val middle = Ear.place(ear, ahead, D3(0.0, 0.0, -3.0), -6.0)
        assertEquals(middle.first, middle.second, 0.001f)
        // Four times as far is about 12 decibels quieter, a quarter of the volume.
        val near = Ear.place(ear, ahead, D3(0.0, 0.0, -4.0), 0.0)
        val far = Ear.place(ear, ahead, D3(0.0, 0.0, -16.0), 0.0)
        assertEquals(near.first / 4, far.first, 0.02f)
        // At the cat itself there is no side and no fall.
        val own = Ear.place(ear, ahead, ear, 0.0)
        assertEquals(own.first, own.second, 0.001f)
        assertTrue(own.first > 0.7f)
    }

    @Test
    fun tapsAreStrongerLongerAndSharperShorter() {
        val soft = Buzz.beat(0.12f, 0.35f) // a step
        val hard = Buzz.beat(1f, 0.1f) // a fall
        val sharp = Buzz.beat(0.5f, 0.9f) // claws
        val dull = Buzz.beat(0.5f, 0.1f)
        assertTrue(soft.first < hard.first && soft.second < hard.second)
        assertTrue(sharp.first < dull.first)
        assertTrue(hard.second in 1..255)
        assertTrue(soft.first >= 10)
    }
}
