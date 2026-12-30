package com.idanmoshe.jerusalemcat

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PointF
import android.view.MotionEvent
import android.view.View
import com.jerusalemcat.play.V2
import kotlin.math.hypot

/** The right thumb leads with a stick that appears where it lands, the left one jumps. As TouchPad.swift. */
@SuppressLint("ViewConstructor")
class HandsView(context: Context, private val hands: Hands) : View(context) {
    /** Any finger that lands, also where there is nothing to press. */
    var touched = {}

    private val dp = resources.displayMetrics.density
    private val reach = 64 * dp
    private val disc = Paint(Paint.ANTI_ALIAS_FLAG)
    private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE; strokeWidth = 4 * dp; strokeCap = Paint.Cap.ROUND }
    private val home = PointF()
    private val knob = PointF()
    private val button = PointF()
    private var stick = NONE // the fingers at work
    private var jump = NONE

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) = settle()
    override fun setPadding(left: Int, top: Int, right: Int, bottom: Int) { super.setPadding(left, top, right, bottom); settle() }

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
        fun disc(at: PointF, size: Int, alpha: Int) { disc.color = Color.argb(alpha, 255, 255, 255); canvas.drawCircle(at.x, at.y, size * dp, disc) }
        disc(home, 72, 42)
        disc(knob, 27, 128)
        disc(button, 43, if (jump == NONE) 56 else 140)
        for (side in intArrayOf(-1, 1)) canvas.drawLine(button.x, button.y - 8 * dp, button.x + side * 14 * dp, button.y + 6 * dp, line)
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(e: MotionEvent): Boolean {
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN, MotionEvent.ACTION_POINTER_DOWN -> down(e.getPointerId(e.actionIndex), e.getX(e.actionIndex), e.getY(e.actionIndex))
            MotionEvent.ACTION_MOVE -> { val i = e.findPointerIndex(stick); if (stick != NONE && i >= 0) lead(e.getX(i), e.getY(i)) }
            MotionEvent.ACTION_POINTER_UP -> up(e.getPointerId(e.actionIndex))
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> letGo()
        }
        invalidate()
        return true
    }

    private fun down(id: Int, x: Float, y: Float) {
        touched()
        if (stick == NONE && x > width * 0.5f && y > height * (if (width > height) 0.3f else 0.5f)) {
            stick = id
            home.set(x, y)
            knob.set(x, y)
        } else if (jump == NONE && hypot(x - button.x, y - button.y) < 78 * dp) {
            jump = id
            hands.press()
        }
    }

    private fun lead(x: Float, y: Float) {
        var dx = x - home.x
        var dy = y - home.y
        val l = hypot(dx, dy)
        if (l > reach) { dx *= reach / l; dy *= reach / l }
        if (l > reach * 1.5f) home.set(x - dx * 1.5f, y - dy * 1.5f) // the ring comes along with a thumb that goes far
        knob.set(home.x + dx, home.y + dy)
        hands.stick = if (l < 5 * dp) V2.zero else V2(dx / reach, dy / reach)
    }

    private fun up(id: Int) {
        if (id == stick) { stick = NONE; hands.stick = V2.zero; rest() }
        if (id == jump) { jump = NONE; hands.jumping = false }
    }

    fun letGo() {
        stick = NONE
        jump = NONE
        hands.letGo()
        rest()
        invalidate()
    }

    private companion object { const val NONE = -1 }
}
