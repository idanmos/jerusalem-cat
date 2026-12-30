package com.idanmoshe.jerusalemcat

import android.app.Activity
import android.os.Bundle
import android.view.Gravity
import android.widget.TextView
import com.jerusalemcat.play.Course
import com.jerusalemcat.play.Pilot
import com.jerusalemcat.play.Runner
import kotlin.concurrent.thread

/** A placeholder until the first real app: the cat runs five seconds of course 1 alone, and the text says where it got to. */
class MainActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val text = TextView(this).apply { gravity = Gravity.CENTER; textSize = 20f }
        setContentView(text)
        thread {
            val result = run(seconds = 5)
            runOnUiThread { text.text = result }
        }
    }

    private fun run(seconds: Int): String {
        val course = Course(assets.open("courses/1.json").bufferedReader().use { it.readText() })
        val cat = Runner(course)
        val pilot = Pilot(cat)
        val dt = 1.0 / 60.0
        repeat(seconds * 60) { cat.step(dt, pilot.steer(dt)) }
        return "The rules run.\nAfter $seconds seconds the cat is at\n%.2f, %.2f, %.2f".format(cat.p.x, cat.p.y, cat.p.z)
    }
}
