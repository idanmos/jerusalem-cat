package com.jerusalemcat.play

/**
 * The lesson, as Idan settled it on Dec 31 playing the iPhone game (plan
 * step 4.8, TASKS "Short onboarding only"): the tutorial explanations in
 * play become a short onboarding only at the start; keep only the joystick
 * explanation, remove the rest - they annoy during play.
 *
 * So Android does not port Play/Lesson.swift (the slow-time hints for jump,
 * side and glide, shown inside a course): there is exactly one explanation,
 * which thumb leads, at the start of a stick run, and it goes at the first
 * push and never comes back. The other ways of steering explain nothing on
 * the screen. [Save.taught] is where "never comes back" is kept, in the same
 * save.json the iPhone writes.
 *
 * Agent: Pixel (Muse by Meta)
 */
object Onboarding {
    /** How far the stick is pushed before the explanation has done its work. */
    const val PUSH = 0.3f

    /** The one explanation shows only here: a stick run, not yet taught, still running. */
    fun shows(steering: Save.Steering, taught: Set<Save.Steering>, running: Boolean): Boolean =
        running && steering == Save.Steering.stick && Save.Steering.stick !in taught

    /** The first real push teaches it; nothing else does, and nothing unteaches it. */
    fun learned(steering: Save.Steering, taught: Set<Save.Steering>, stickLength: Float): Boolean =
        steering == Save.Steering.stick && Save.Steering.stick !in taught && stickLength > PUSH
}
