package com.idanmoshe.jerusalemcat

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PointF
import android.os.Handler
import android.os.Looper
import android.view.MotionEvent
import android.view.View
import com.jerusalemcat.play.Hands
import com.jerusalemcat.play.Save
import com.jerusalemcat.play.V2
import kotlin.math.abs
import kotlin.math.hypot

/**
 * Where the hands meet the picture, as TouchPad.swift has it (plan step 4.5).
 * Stick: the right thumb leads with a stick that appears where it lands, the
 * left one jumps, any other finger turns the view. Strokes: the cat runs by
 * itself, short strokes go left, right, up and down, and a touch jumps.
 * Tilt: every touch jumps, the phone itself leads. When a keyboard or a
 * controller is in use nothing is drawn, and a finger brings it back.
 */
@SuppressLint("ViewConstructor")
class HandsView(context: Context, private val hands: Hands) : View(context) {
    /** Any finger that lands, also where there is nothing to press. */
    var touched = {}

    var steering = Save.Steering.stick
        set(value) {
            if (field != value) {
                field = value
                letGo()
            }
        }
    var quiet = false // a keyboard or a controller is in use
        set(value) {
            field = value
            invalidate()
        }

    private val dp = resources.displayMetrics.density
    private val reach = 64 * dp
    private val disc = Paint(Paint.ANTI_ALIAS_FLAG)
    private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.WHITE; strokeWidth = 4 * dp; strokeCap = Paint.Cap.ROUND
    }
    private val home = PointF()
    private val knob = PointF()
    private val button = PointF()
    private var stick = NONE // the fingers at work
    private var jump = NONE
    private val lookAt = mutableMapOf<Int, PointF>()

    // Strokes and tilt: one finger, as swipe.js of the web game.
    private val later = Handler(Looper.getMainLooper())
    private var finger = NONE
    private var from = PointF()
    private var last = Stroke.none
    private var pressedAt = 0L
    private enum class Stroke { none, left, right, up, down }

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) = settle()
    override fun setPadding(left: Int, top: Int, right: Int, bottom: Int) {
        super.setPadding(left, top, right, bottom); settle()
    }

    private fun settle() {
        button.set(paddingLeft + 78 * dp, height - paddingBottom - 92 * dp)
        if (stick == NONE) rest()
        invalidate()
    }

    private fun rest() {
        home.set(width - paddingRight - 96 * dp, height - paddingBottom - 104 * dp)
        knob.set(home)
    }

    override fun onDraw(canvas: Canvas) {
        if (quiet || steering != Save.Steering.stick) return
        fun disc(at: PointF, size: Int, alpha: Int) {
            disc.color = Color.argb(alpha, 255, 255, 255)
            canvas.drawCircle(at.x, at.y, size * dp, disc)
        }
        disc(home, 72, 42)
        disc(knob, 27, 128)
        disc(button, 43, if (jump == NONE) 56 else 140)
        for (side in intArrayOf(-1, 1)) {
            canvas.drawLine(button.x, button.y - 8 * dp, button.x + side * 14 * dp, button.y + 6 * dp, line)
        }
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(e: MotionEvent): Boolean {
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN, MotionEvent.ACTION_POINTER_DOWN ->
                down(e.getPointerId(e.actionIndex), e.getX(e.actionIndex), e.getY(e.actionIndex))
            MotionEvent.ACTION_MOVE -> move(e)
            MotionEvent.ACTION_POINTER_UP -> up(e.getPointerId(e.actionIndex))
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> endAll()
        }
        invalidate()
        return true
    }

    private fun down(id: Int, x: Float, y: Float) {
        touched()
        if (steering != Save.Steering.stick) {
            if (finger == NONE) put(id, x, y)
            return
        }
        if (stick == NONE && x > width * 0.5f && y > height * (if (width > height) 0.3f else 0.5f)) {
            stick = id
            home.set(x, y)
            knob.set(x, y)
        } else if (jump == NONE && hypot(x - button.x, y - button.y) < 78 * dp) {
            jump = id
            hop()
        } else {
            lookAt[id] = PointF(x, y)
        }
    }

    private fun move(e: MotionEvent) {
        if (finger != NONE) {
            if (steering == Save.Steering.swipe) {
                val i = e.findPointerIndex(finger)
                if (i >= 0) slide(e.getX(i), e.getY(i))
            }
            return
        }
        for (i in 0 until e.pointerCount) {
            val id = e.getPointerId(i)
            val x = e.getX(i)
            val y = e.getY(i)
            when (id) {
                stick -> lead(x, y)
                else -> lookAt[id]?.let { was ->
                    hands.drag(V2(x - was.x, y - was.y))
                    was.set(x, y)
                }
            }
        }
    }

    private fun lead(x: Float, y: Float) {
        var dx = x - home.x
        var dy = y - home.y
        val l = hypot(dx, dy)
        if (l > reach) { dx *= reach / l; dy *= reach / l }
        if (l > reach * 1.5f) home.set(x - dx * 1.5f, y - dy * 1.5f) // the ring comes along with a thumb that goes far
        knob.set(home.x + dx, home.y + dy)
        hands.finger.stick = if (l < 5 * dp) V2.zero else V2(dx / reach, dy / reach)
    }

    private fun up(id: Int) {
        if (id == finger) lift()
        if (id == stick) { stick = NONE; hands.finger.stick = V2.zero; rest() }
        if (id == jump) { jump = NONE; hands.finger.jump = false }
        lookAt.remove(id)
    }

    // MARK: one finger

    private fun put(id: Int, x: Float, y: Float) {
        finger = id
        from.set(x, y)
        last = Stroke.none
        if (steering == Save.Steering.tilt) return hop()
        // A finger that stays in place this long is no stroke, so the jump need not wait for it to lift.
        later.postDelayed({ if (finger == id) touch() }, 75)
    }

    private fun touch() {
        if (last == Stroke.none) {
            last = Stroke.up
            hop()
        }
    }

    private fun hop() {
        pressedAt = System.currentTimeMillis()
        hands.finger.jump = true
        hands.press()
    }

    private fun slide(x: Float, y: Float) {
        val dx = x - from.x
        val dy = y - from.y
        val flat = abs(dx) > abs(dy)
        val way = if (flat) (if (dx < 0) Stroke.left else Stroke.right)
        else if (dy < 0) Stroke.up else Stroke.down
        // A second stroke in the same direction has to be a clear one.
        if (maxOf(abs(dx), abs(dy)) < (if (way == last) 60 else 16) * dp) return
        last = way
        from.set(x, y)
        when (way) {
            Stroke.up -> hop()
            Stroke.down -> { hands.finger.jump = false; hands.finger.down = true }
            Stroke.left -> hands.stroke(V2(-1f, 0f))
            Stroke.right -> hands.stroke(V2(1f, 0f))
            Stroke.none -> Unit
        }
    }

    private fun lift() {
        touch()
        finger = NONE
        hands.finger.down = false
        // A short touch still makes a full jump.
        val pressed = pressedAt
        val wait = maxOf(0L, 280 - (System.currentTimeMillis() - pressed))
        later.postDelayed({
            if (pressedAt == pressed && finger == NONE && jump == NONE) hands.finger.jump = false
        }, wait)
    }

    /** Every finger is up. What a keyboard or controller holds is not the fingers' to let go. */
    private fun endAll() {
        val oneFinger = finger != NONE
        if (oneFinger) lift()
        stick = NONE
        jump = NONE
        lookAt.clear()
        // A short touch still makes a full jump: lift() has already said when
        // the jump ends, so it is not ended here as well.
        val jumping = hands.finger.jump
        hands.finger = Hands.Held()
        if (oneFinger) hands.finger.jump = jumping
        rest()
        invalidate()
    }

    /** The game is not in front, or the steering changed: everything is let go. */
    fun letGo() {
        later.removeCallbacksAndMessages(null)
        stick = NONE
        jump = NONE
        finger = NONE
        lookAt.clear()
        hands.letGo()
        rest()
        invalidate()
    }

    private companion object { const val NONE = -1 }
}
