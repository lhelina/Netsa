package com.example.netsa_mobile

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.PointF
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.TextView
import kotlin.math.hypot

object SosOverlayManager {
    private const val PREFS_NAME = "netsa_sos_prefs"
    private const val KEY_HANDLE_Y_FRACTION = "overlay_handle_y_fraction"
    private const val KEY_HANDLE_RIGHT_EDGE = "overlay_handle_right_edge"

    private val mainHandler = Handler(Looper.getMainLooper())
    private var handleView: View? = null
    private var handleParams: WindowManager.LayoutParams? = null
    private var padView: View? = null

    fun sync(context: Context) {
        val appContext = context.applicationContext
        mainHandler.post {
            val config = SosStorage.loadConfig(appContext)
            val canOverlay = Settings.canDrawOverlays(appContext)
            if (SosProtectionService.isRunning &&
                config.protectionActive &&
                config.lGestureEnabled &&
                canOverlay
            ) {
                if (padView == null) {
                    ensureHandleVisible(appContext)
                }
            } else {
                hideAllImmediate(appContext)
            }
        }
    }

    fun showPad(context: Context) {
        val appContext = context.applicationContext
        mainHandler.post {
            if (!Settings.canDrawOverlays(appContext)) return@post
            if (padView != null) return@post
            val wm = appContext.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
                ?: return@post

            // Temporarily hide the edge pill while the full-screen L-pad is open.
            removeHandleImmediate(wm)

            val pad = buildOverlayPadView(appContext, wm)
            val params = WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
                overlayWindowType(),
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                    WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
                PixelFormat.TRANSLUCENT,
            ).apply {
                gravity = Gravity.TOP or Gravity.START
            }

            runCatching {
                wm.addView(pad, params)
                padView = pad
            }.onFailure {
                sync(appContext)
            }
        }
    }

    fun hidePad(context: Context) {
        val appContext = context.applicationContext
        mainHandler.post {
            val wm = appContext.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
                ?: return@post
            removePadImmediate(wm)
            sync(appContext)
        }
    }

    fun hideAll(context: Context) {
        val appContext = context.applicationContext
        mainHandler.post { hideAllImmediate(appContext) }
    }

    private fun hideAllImmediate(appContext: Context) {
        val wm = appContext.getSystemService(Context.WINDOW_SERVICE) as? WindowManager ?: return
        removePadImmediate(wm)
        removeHandleImmediate(wm)
    }

    private fun removeHandleImmediate(wm: WindowManager) {
        handleView?.let { view ->
            runCatching { wm.removeViewImmediate(view) }
        }
        handleView = null
        handleParams = null
    }

    private fun removePadImmediate(wm: WindowManager) {
        padView?.let { view ->
            runCatching { wm.removeViewImmediate(view) }
        }
        padView = null
    }

    private fun ensureHandleVisible(appContext: Context) {
        if (handleView != null) return
        val wm = appContext.getSystemService(Context.WINDOW_SERVICE) as? WindowManager ?: return
        val metrics = appContext.resources.displayMetrics
        val prefs = appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val yFraction = prefs.getFloat(KEY_HANDLE_Y_FRACTION, 0.38f).coerceIn(0.12f, 0.82f)
        val onRightEdge = prefs.getBoolean(KEY_HANDLE_RIGHT_EDGE, false)

        val widthPx = dp(appContext, 30)
        val heightPx = dp(appContext, 68)
        val yPx = (metrics.heightPixels * yFraction).toInt()

        val params = WindowManager.LayoutParams(
            widthPx,
            heightPx,
            overlayWindowType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = if (onRightEdge) metrics.widthPixels - widthPx else 0
            y = yPx
        }

        val pill = buildEdgeHandleView(appContext, wm, params, widthPx, heightPx)
        runCatching {
            wm.addView(pill, params)
            handleView = pill
            handleParams = params
        }
    }

    private fun buildEdgeHandleView(
        appContext: Context,
        wm: WindowManager,
        params: WindowManager.LayoutParams,
        widthPx: Int,
        heightPx: Int,
    ): View {
        val prefs = appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val onRightEdge = prefs.getBoolean(KEY_HANDLE_RIGHT_EDGE, false)
        val cornerPx = dp(appContext, 16).toFloat()

        fun makeBg(active: Boolean, rightEdge: Boolean): GradientDrawable {
            val radii = if (rightEdge) {
                floatArrayOf(cornerPx, cornerPx, 0f, 0f, 0f, 0f, cornerPx, cornerPx)
            } else {
                floatArrayOf(0f, 0f, cornerPx, cornerPx, cornerPx, cornerPx, 0f, 0f)
            }
            return GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadii = radii
                setColor(Color.parseColor(if (active) "#E68A1B47" else "#B88A1B47"))
                setStroke(dp(appContext, 1), Color.parseColor("#66FFFFFF"))
            }
        }

        val label = TextView(appContext).apply {
            text = "L"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            background = makeBg(active = false, rightEdge = onRightEdge)
            contentDescription = "Open Netsa L-gesture SOS pad"
        }

        val touchSlop = ViewConfiguration.get(appContext).scaledTouchSlop.toFloat()
        var downRawX = 0f
        var downRawY = 0f
        var startX = 0
        var startY = 0
        var dragging = false
        var longPressArmed = false

        val longPressRunnable = Runnable {
            longPressArmed = true
            label.background = makeBg(active = true, rightEdge = params.x > 0)
            vibrateTiny(appContext)
        }

        label.setOnTouchListener { _, event ->
            val metrics = appContext.resources.displayMetrics
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downRawX = event.rawX
                    downRawY = event.rawY
                    startX = params.x
                    startY = params.y
                    dragging = false
                    longPressArmed = false
                    mainHandler.postDelayed(longPressRunnable, 320L)
                    true
                }

                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - downRawX
                    val dy = event.rawY - downRawY
                    if (longPressArmed) {
                        dragging = true
                        params.x = (startX + dx.toInt()).coerceIn(0, metrics.widthPixels - widthPx)
                        params.y = (startY + dy.toInt()).coerceIn(
                            dp(appContext, 48),
                            metrics.heightPixels - heightPx - dp(appContext, 48),
                        )
                        runCatching { wm.updateViewLayout(label, params) }
                    } else if (hypot(dx, dy) > touchSlop) {
                        mainHandler.removeCallbacks(longPressRunnable)
                        // Quick inward swipe from the edge opens the full-screen L-pad immediately.
                        val swipedInward = if (startX == 0) dx > dp(appContext, 18) else dx < -dp(appContext, 18)
                        if (swipedInward) {
                            showPad(appContext)
                        }
                    }
                    true
                }

                MotionEvent.ACTION_UP -> {
                    mainHandler.removeCallbacks(longPressRunnable)
                    if (longPressArmed || dragging) {
                        val snapRight = params.x + widthPx / 2 >= metrics.widthPixels / 2
                        params.x = if (snapRight) metrics.widthPixels - widthPx else 0
                        label.background = makeBg(active = false, rightEdge = snapRight)
                        runCatching { wm.updateViewLayout(label, params) }
                        val yFrac = (params.y.toFloat() / metrics.heightPixels.toFloat())
                            .coerceIn(0.12f, 0.82f)
                        prefs.edit()
                            .putFloat(KEY_HANDLE_Y_FRACTION, yFrac)
                            .putBoolean(KEY_HANDLE_RIGHT_EDGE, snapRight)
                            .apply()
                    } else {
                        val dist = hypot(event.rawX - downRawX, event.rawY - downRawY)
                        if (dist <= touchSlop * 2f) {
                            showPad(appContext)
                        }
                    }
                    true
                }

                MotionEvent.ACTION_CANCEL -> {
                    mainHandler.removeCallbacks(longPressRunnable)
                    label.background = makeBg(active = false, rightEdge = params.x > 0)
                    true
                }

                else -> false
            }
        }

        return label
    }

    private fun buildOverlayPadView(appContext: Context, wm: WindowManager): View {
        var triggered = false
        val contactsCount = SosStorage.loadContacts(appContext).size
        val statusLabel = TextView(appContext).apply {
            text = if (contactsCount > 0) {
                "Draw L to send SOS to $contactsCount contact(s) · Hold handle to move"
            } else {
                "No emergency contacts saved yet · Open Netsa to add"
            }
            textSize = 14f
            setTextColor(Color.parseColor("#EEDCE4"))
            setPadding(dp(appContext, 20), dp(appContext, 52), dp(appContext, 96), dp(appContext, 12))
        }

        val root = object : FrameLayout(appContext) {
            override fun dispatchKeyEvent(event: KeyEvent): Boolean {
                if (event.keyCode == KeyEvent.KEYCODE_BACK && event.action == KeyEvent.ACTION_UP) {
                    hidePad(appContext)
                    return true
                }
                return super.dispatchKeyEvent(event)
            }
        }.apply {
            setBackgroundColor(Color.parseColor("#D40D0B0E"))
            isFocusableInTouchMode = true
            requestFocus()
        }

        val canvasView = OverlayGestureCanvasView(appContext) { points ->
            if (triggered) return@OverlayGestureCanvasView
            if (LGestureRecognizer.isLetterL(points)) {
                triggered = true
                statusLabel.text = "Sending SOS SMS + location…"
                statusLabel.setTextColor(Color.parseColor("#F48FB1"))
                SosDispatcher.triggerAsync(
                    context = appContext,
                    triggerSource = "External L-gesture",
                ) { result ->
                    mainHandler.post {
                        val summary = (result["statusSummary"] as? String) ?: "Alert finished"
                        statusLabel.text = summary
                        mainHandler.postDelayed({
                            hidePad(appContext)
                        }, 1200L)
                    }
                }
            } else {
                statusLabel.text = "Not recognized — draw straight down, then right"
                statusLabel.setTextColor(Color.parseColor("#F2B8C6"))
            }
        }

        root.addView(
            canvasView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            ),
        )

        root.addView(
            statusLabel,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP or Gravity.START,
            ),
        )

        val closeButton = TextView(appContext).apply {
            text = "Dismiss"
            textSize = 14f
            setTextColor(Color.WHITE)
            setPadding(dp(appContext, 18), dp(appContext, 52), dp(appContext, 20), dp(appContext, 16))
            setOnClickListener {
                removePadImmediate(wm)
                sync(appContext)
            }
        }
        root.addView(
            closeButton,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP or Gravity.END,
            ),
        )

        return root
    }

    private fun overlayWindowType(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

    private fun dp(context: Context, value: Int): Int =
        TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value.toFloat(),
            context.resources.displayMetrics,
        ).toInt()

    private fun vibrateTiny(context: Context) {
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = context.getSystemService(VibratorManager::class.java)
                vm?.defaultVibrator?.vibrate(
                    VibrationEffect.createOneShot(35, VibrationEffect.DEFAULT_AMPLITUDE),
                )
            } else {
                @Suppress("DEPRECATION")
                val v = context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    v?.vibrate(VibrationEffect.createOneShot(35, VibrationEffect.DEFAULT_AMPLITUDE))
                } else {
                    @Suppress("DEPRECATION")
                    v?.vibrate(35)
                }
            }
        }
    }
}

private class OverlayGestureCanvasView(
    context: Context,
    private val onStrokeComplete: (List<PointF>) -> Unit,
) : View(context) {
    private val points = mutableListOf<PointF>()
    private val path = Path()
    private val guidePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.parseColor("#24FFFFFF")
        style = Paint.Style.STROKE
        strokeWidth = 6f
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
    }
    private val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.parseColor("#D65B91")
        style = Paint.Style.STROKE
        strokeWidth = 12f
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val w = width.toFloat()
        val h = height.toFloat()
        if (w > 0f && h > 0f) {
            val guide = Path().apply {
                moveTo(w * 0.34f, h * 0.30f)
                lineTo(w * 0.34f, h * 0.68f)
                lineTo(w * 0.68f, h * 0.68f)
            }
            canvas.drawPath(guide, guidePaint)
        }
        canvas.drawPath(path, strokePaint)
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                points.clear()
                path.reset()
                points.add(PointF(event.x, event.y))
                path.moveTo(event.x, event.y)
                invalidate()
                return true
            }

            MotionEvent.ACTION_MOVE -> {
                points.add(PointF(event.x, event.y))
                path.lineTo(event.x, event.y)
                invalidate()
                return true
            }

            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                points.add(PointF(event.x, event.y))
                path.lineTo(event.x, event.y)
                invalidate()
                onStrokeComplete(points.toList())
                postDelayed({
                    points.clear()
                    path.reset()
                    invalidate()
                }, 350L)
                return true
            }
        }
        return super.onTouchEvent(event)
    }
}
