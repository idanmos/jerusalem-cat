package com.idanmoshe.jerusalemcat

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.text.SpannableString
import android.text.Spanned
import android.text.method.LinkMovementMethod
import android.text.style.ClickableSpan
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import com.jerusalemcat.play.City
import com.jerusalemcat.play.CityCamera
import com.jerusalemcat.play.Loading
import com.jerusalemcat.play.Save
import java.security.MessageDigest
import kotlin.concurrent.thread
import kotlin.math.max

/**
 * The screens around the run (plan steps 4.3, 4.4, 4.9), in the iPhone's
 * look (Style.swift): night, lit stone, lantern yellow, the red of the
 * cape for what comes next. The words are the catalog's, in both
 * languages; nothing here decides what a button does - MainActivity
 * wires every button to the same choices a key or a controller makes.
 */
object Look {
    val night = Color.rgb(14, 20, 41)
    val stone = Color.rgb(255, 242, 219)
    val lamp = Color.rgb(255, 194, 92)
    val cape = Color.rgb(204, 51, 38)
    val capeDark = Color.rgb(148, 26, 28)
    val ginger = Color.rgb(245, 140, 51)
    val pomegranate = Color.rgb(242, 77, 77)
    val sea = Color.rgb(41, 115, 158)
    val dawn = Color.rgb(168, 196, 214) // the loading sky, so nothing flashes

    fun dp(context: Context, value: Float): Int =
        (value * context.resources.displayMetrics.density).toInt()

    fun capsule(context: Context, fill: Int, rim: Int? = null): GradientDrawable =
        GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dp(context, 28f).toFloat()
            setColor(fill)
            if (rim != null) setStroke(dp(context, 1.5f), rim)
        }

    /** A menu window: the night as glass, with a lantern's rim. */
    fun pane(context: Context): GradientDrawable = GradientDrawable(
        GradientDrawable.Orientation.TOP_BOTTOM,
        intArrayOf(Color.argb(225, 14, 20, 41), Color.argb(242, 14, 20, 41)),
    ).apply {
        shape = GradientDrawable.RECTANGLE
        cornerRadius = dp(context, 30f).toFloat()
        setStroke(dp(context, 1.5f), Color.argb(200, 255, 194, 92))
    }

    fun words(context: Context, text: CharSequence, size: Float, bold: Boolean = false): TextView =
        TextView(context).apply {
            this.text = text
            textSize = size
            setTextColor(stone)
            gravity = Gravity.CENTER
            if (bold) typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setShadowLayer(4f, 0f, 1f, Color.BLACK)
        }

    /** The one red button that says what comes next, or a plain one. [picked] is what a key would press. */
    fun button(
        context: Context,
        text: CharSequence,
        big: Boolean = false,
        picked: Boolean = false,
        onClick: () -> Unit,
    ): Button = Button(context).apply {
        this.text = text
        isAllCaps = false
        textSize = if (big) 19f else 17f
        typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        setTextColor(stone)
        background = capsule(
            context,
            if (big) cape else Color.argb(46, 255, 242, 219),
            if (picked) lamp else if (big) Color.argb(160, 255, 194, 92) else null,
        )
        if (picked) background = capsule(context, if (big) capeDark else Color.argb(90, 255, 194, 92), lamp)
        minHeight = dp(context, 52f)
        setPadding(dp(context, 22f), dp(context, 12f), dp(context, 22f), dp(context, 12f))
        setOnClickListener { onClick() }
    }

    fun column(context: Context, gap: Float = 12f): LinearLayout =
        LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            // Children get their gap from the margins MainActivity sets;
            // this only keeps the column itself centred.
            setPadding(dp(context, 24f), dp(context, 20f), dp(context, 24f), dp(context, 20f))
            tag = gap
        }

    fun spaced(view: View, context: Context, top: Float = 0f, bottom: Float = 0f): View {
        view.layoutParams = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        ).apply {
            topMargin = dp(context, top)
            bottomMargin = dp(context, bottom)
        }
        return view
    }

    /**
     * The credit of the map, always visible on the loading screen and on
     * the city map, with its links on the map (AGENTS.md: never take it
     * out). The words are the catalog's; the links are the iPhone's.
     */
    fun mapCredit(context: Context, links: Boolean, open: (String) -> Unit): TextView {
        val plain = context.getString(R.string.map_credit)
        val view = words(context, plain, 11f).apply {
            setShadowLayer(3f, 0f, 1f, Color.BLACK)
            alpha = 0.95f
        }
        if (links) {
            val text = SpannableString(plain)
            fun link(word: String, url: String) {
                val at = plain.indexOf(word)
                if (at < 0) return
                text.setSpan(object : ClickableSpan() {
                    override fun onClick(widget: View) = open(url)
                    override fun updateDrawState(ds: android.text.TextPaint) {
                        ds.color = stone
                        ds.isUnderlineText = true
                    }
                }, at, at + word.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            }
            link("OpenStreetMap contributors", "https://www.openstreetmap.org/copyright")
            link("Overture Maps Foundation", "https://overturemaps.org")
            view.text = text
            view.movementMethod = LinkMovementMethod.getInstance()
        }
        return view
    }

    /**
     * A text of the catalog by its English key, as City.json names places
     * and hints in English and the catalog carries both languages. The
     * resource name is made the way android/tools/words.py makes it.
     */
    fun catalog(context: Context, english: String): String {
        val id = context.resources.getIdentifier(resourceName(english), "string", context.packageName)
        return if (id != 0) context.getString(id) else english
    }

    fun resourceName(key: String): String {
        if (key == "Jerusalem Cat") return "app_name"
        var name = key.replace(Regex("%(@|lld|ld|d|f)"), " ")
            .lowercase().replace(Regex("[^a-z0-9]+"), "_").trim('_')
        if (name.isEmpty()) name = "text"
        if (name[0].isDigit()) name = "t_$name"
        if (name.length > 48) {
            val hash = MessageDigest.getInstance("SHA-1").digest(key.toByteArray(Charsets.UTF_8))
                .joinToString("") { "%02x".format(it) }.take(6)
            name = name.take(41).trimEnd('_') + "_" + hash
        }
        return name
    }
}

/** Three paw prints, one for each kitten; those that were found are lit. Drawn, as no font here has a paw. */
class PawsView(context: Context, private val found: Int, private val size: Float = 22f) : View(context) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)

    init {
        val side = Look.dp(context, size * 3.6f)
        minimumWidth = side
        minimumHeight = Look.dp(context, size * 1.2f)
        contentDescription = "$found/3"
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        setMeasuredDimension(minimumWidth, minimumHeight)
    }

    override fun onDraw(canvas: Canvas) {
        val unit = Look.dp(context, size).toFloat()
        for (i in 0 until 3) {
            val on = (found shr i) and 1 > 0
            paint.color = if (on) Look.ginger else Color.argb(72, 255, 242, 219)
            drawPaw(canvas, (width - minimumWidth) / 2f + unit * (0.6f + i * 1.25f), height / 2f, unit * if (on) 0.5f else 0.43f, paint)
        }
    }

    companion object {
        /** A pad and four toes, centred at [x], [y], about [r] across. */
        fun drawPaw(canvas: Canvas, x: Float, y: Float, r: Float, paint: Paint) {
            canvas.drawOval(RectF(x - r * 0.62f, y - r * 0.1f, x + r * 0.62f, y + r * 0.85f), paint)
            val toes = listOf(-0.78f to -0.28f, -0.28f to -0.62f, 0.28f to -0.62f, 0.78f to -0.28f)
            for ((dx, dy) in toes) {
                canvas.drawOval(
                    RectF(x + dx * r - r * 0.24f, y + dy * r - r * 0.3f, x + dx * r + r * 0.24f, y + dy * r + r * 0.3f),
                    paint,
                )
            }
        }
    }
}

/**
 * What is seen while a place opens (plan step 4.3): the cat flies over
 * the roofs of the Old City, the pictures the game itself drew in
 * ios/Data/Loading, copied into the app by the build. The sky and the
 * cat are small and are read at once, so the first picture is there
 * within a second; the city, the heavy one, is read beside them and
 * joins when it is ready. Paw prints light up with what is loaded, and
 * the map credit stands at the foot, always.
 */
class LoadingView(context: Context) : View(context) {
    var progress: Double = 0.0
        set(value) {
            field = value.coerceIn(0.0, 1.0)
            invalidate()
        }

    private val wide = resources.displayMetrics.widthPixels > resources.displayMetrics.heightPixels
    private var sky: Bitmap? = picture(if (wide) "sky_wide.jpg" else "sky.jpg", 900)
    private var cat: Bitmap? = picture("cat.png", 700)
    @Volatile private var city: Bitmap? = null
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    private val text = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Look.stone
        textAlign = Paint.Align.CENTER
        setShadowLayer(6f, 0f, 2f, Color.argb(160, 0, 0, 0))
    }

    init {
        isClickable = false
        contentDescription = context.getString(R.string.jerusalem_is_waking_up)
        thread {
            val made = picture(if (wide) "city_wide.png" else "city.png", 1400)
            if (made != null) post { city = made; invalidate() }
        }
    }

    /** A loading picture from the assets, no wider than [most] dots: the screen needs no more. */
    private fun picture(name: String, most: Int): Bitmap? = runCatching {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        context.assets.open("loading/$name").use { BitmapFactory.decodeStream(it, null, bounds) }
        var sample = 1
        while (bounds.outWidth / (sample * 2) >= most) sample *= 2
        val options = BitmapFactory.Options().apply { inSampleSize = sample }
        context.assets.open("loading/$name").use { BitmapFactory.decodeStream(it, null, options) }
    }.getOrNull()

    override fun onDraw(canvas: Canvas) {
        canvas.drawColor(Look.dawn)
        sky?.let { cover(canvas, it, 0f) }
        city?.let { cover(canvas, it, 1f) } // its foot on the foot of the screen, as on the iPhone
        cat?.let {
            val w = width * if (wide) 0.34f else 0.62f
            val h = w * it.height / it.width
            val x = if (wide) width * 0.52f else width * 0.16f
            val y = if (wide) height * 0.18f else height * 0.30f
            canvas.drawBitmap(it, null, RectF(x, y, x + w, y + h), paint)
        }
        // The night rises from the foot, so the words are read.
        paint.shader = LinearGradient(
            0f, height * 0.45f, 0f, height.toFloat(),
            Color.TRANSPARENT, Color.argb(205, 14, 20, 41), Shader.TileMode.CLAMP,
        )
        canvas.drawRect(0f, height * 0.45f, width.toFloat(), height.toFloat(), paint)
        paint.shader = null

        val dp = resources.displayMetrics.density
        text.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        text.textSize = 44f * dp
        canvas.drawText(context.getString(R.string.app_name), width / 2f, 74f * dp, text)
        text.textSize = 19f * dp
        val foot = height - 30f * dp
        canvas.drawText(context.getString(R.string.map_credit), width / 2f, foot, text.apply { textSize = 11f * dp })
        text.textSize = 19f * dp
        canvas.drawText(context.getString(R.string.jerusalem_is_waking_up), width / 2f, foot - 86f * dp, text)
        // A cat walks by: one print after the other is lit, left, right, left.
        for (i in 0 until Loading.PRINTS) {
            val on = Loading.lit(progress, i)
            paint.color = if (on) Look.lamp else Color.argb(77, 255, 242, 219)
            val x = width / 2f + (i - (Loading.PRINTS - 1) / 2f) * 30f * dp
            val y = foot - 48f * dp + if (i % 2 == 0) -5f * dp else 5f * dp
            PawsView.drawPaw(canvas, x, y, (if (on) 11f else 9f) * dp, paint)
        }
    }

    /** Fills the screen with [bitmap], cropping the sides; [foot] 1 keeps its foot on the screen's. */
    private fun cover(canvas: Canvas, bitmap: Bitmap, foot: Float) {
        val scale = max(width.toFloat() / bitmap.width, height.toFloat() / bitmap.height)
        val w = bitmap.width * scale
        val h = bitmap.height * scale
        val top = (height - h) * foot
        canvas.drawBitmap(
            bitmap,
            Rect(0, 0, bitmap.width, bitmap.height),
            RectF((width - w) / 2, top, (width + w) / 2, top + h),
            paint,
        )
    }
}

/**
 * The ways of the courses and the streets between them, drawn over the
 * small city and under the pins, as MapScreen.swift draws them: every
 * course's way in cape red, the order of a visit as lamp dots along the
 * streets, and the picked place's way in stone.
 */
class MapLinesView(context: Context) : View(context) {
    var city: City? = null
    var camera: CityCamera? = null
    var chosen: Int = 1
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
    }

    init {
        isClickable = false
    }

    override fun onDraw(canvas: Canvas) {
        val city = city ?: return
        val camera = camera ?: return
        if (width == 0 || height == 0) return
        val dp = resources.displayMetrics.density
        paint.pathEffect = null
        paint.color = Color.argb(205, 204, 51, 38)
        paint.strokeWidth = 3f * dp
        for (pin in city.courses) line(canvas, camera, pin.path)
        // The streets: a dark edge, so the dots are seen on pale houses.
        paint.pathEffect = android.graphics.DashPathEffect(floatArrayOf(0.1f, 10f * dp), 0f)
        paint.color = Color.argb(180, 14, 20, 41)
        paint.strokeWidth = 6f * dp
        for (pin in city.courses) line(canvas, camera, pin.road)
        paint.color = Look.lamp
        paint.strokeWidth = 3.6f * dp
        for (pin in city.courses) line(canvas, camera, pin.road)
        paint.pathEffect = null
        city.pin(chosen)?.let { pin ->
            paint.color = Look.stone
            paint.strokeWidth = 5f * dp
            line(canvas, camera, pin.path)
        }
    }

    /** A soft line through points of the city. What is far off the screen is left out. */
    private fun line(canvas: Canvas, camera: CityCamera, points: List<com.jerusalemcat.play.V3>) {
        val path = Path()
        var last: Pair<Float, Float>? = null
        for (point in points) {
            val at = camera.seen(point)
            if (at == null || kotlin.math.abs(at.x - 0.5f) >= 0.8f || kotlin.math.abs(at.y - 0.5f) >= 0.8f) {
                last?.let { path.lineTo(it.first, it.second) }
                last = null
                continue
            }
            val here = at.x * width to at.y * height
            val was = last
            if (was == null) path.moveTo(here.first, here.second)
            else path.quadTo(was.first, was.second, (was.first + here.first) / 2, (was.second + here.second) / 2)
            last = here
        }
        last?.let { path.lineTo(it.first, it.second) }
        canvas.drawPath(path, paint)
    }
}

/** The three ways of steering, the chosen one lit, as SteeringPicker has them. */
fun steeringRow(
    context: Context,
    chosen: Save.Steering,
    tiltIsThere: Boolean,
    picked: Save.Steering?,
    choose: (Save.Steering) -> Unit,
): LinearLayout {
    val ways = mutableListOf(
        Save.Steering.stick to R.string.stick,
        Save.Steering.swipe to R.string.swipes,
    )
    if (tiltIsThere) ways += Save.Steering.tilt to R.string.tilt
    return LinearLayout(context).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER
        background = Look.capsule(context, Color.argb(140, 14, 20, 41))
        setPadding(Look.dp(context, 4f), Look.dp(context, 4f), Look.dp(context, 4f), Look.dp(context, 4f))
        for ((way, name) in ways) {
            addView(Button(context).apply {
                text = context.getString(name)
                isAllCaps = false
                textSize = 15f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                setTextColor(if (chosen == way) Look.night else Look.stone)
                background = Look.capsule(
                    context,
                    if (chosen == way) Look.lamp else Color.TRANSPARENT,
                    if (picked == way) Look.lamp else null,
                )
                minHeight = Look.dp(context, 48f)
                setOnClickListener { choose(way) }
                layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
            })
        }
    }
}
