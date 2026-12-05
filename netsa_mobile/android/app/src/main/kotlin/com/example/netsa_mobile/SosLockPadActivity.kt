package com.example.netsa_mobile

import android.app.Activity
import android.app.ActivityOptions
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PointF
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.TextView

class SosLockPadActivity : Activity() {
    companion object {
        fun launch(context: Context) {
            val appContext = context.applicationContext
            val intent = Intent(appContext, SosLockPadActivity::class.java).apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP or
                        Intent.FLAG_ACTIVITY_NO_ANIMATION,
                )
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                val pi = PendingIntent.getActivity(appContext, 202, intent, flags)
                val opts = ActivityOptions.makeBasic()
                    .setPendingIntentBackgroundActivityStartMode(
                        ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED,
                    )
                val sent = runCatching {
                    pi.send(appContext, 0, null, null, null, null, opts.toBundle())
                    true
                }.getOrDefault(false)
                if (sent) return
            }
            appContext.startActivity(intent)
        }
    }

    private lateinit var statusLabel: TextView
    private var triggered = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
            )
        }

        val root = FrameLayout(this).apply {
            setBackgroundColor(Color.parseColor("#0D0B0E"))
        }

        val contactsCount = SosStorage.loadContacts(this).size
        val canvasView = LockGestureCanvasView(this) { points ->
            if (triggered) return@LockGestureCanvasView
            if (LGestureRecognizer.isLetterL(points)) {
                triggered = true
                statusLabel.text = "Sending SOS SMS + location…"
                statusLabel.setTextColor(Color.parseColor("#F48FB1"))
                SosDispatcher.triggerAsync(
                    context = this,
                    triggerSource = "Lock-screen L-gesture",
                ) { result ->
                    Handler(Looper.getMainLooper()).post {
                        val summary = (result["statusSummary"] as? String) ?: "Alert finished"
                        statusLabel.text = summary
                        Handler(Looper.getMainLooper()).postDelayed({
                            if (!isFinishing) finish()
                        }, 1100L)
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

        statusLabel = TextView(this).apply {
            text = if (contactsCount > 0) {
                "Draw L to send SOS to $contactsCount contact(s) · Phone stays locked"
            } else {
                "No emergency contacts saved yet · Open Netsa to add"
            }
            textSize = 14f
            setTextColor(Color.parseColor("#B8A6AF"))
            setPadding(40, 80, 180, 20)
        }
        root.addView(
            statusLabel,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP or Gravity.START,
            ),
        )

        val closeButton = TextView(this).apply {
            text = "Dismiss"
            textSize = 14f
            setTextColor(Color.parseColor("#D8C7D0"))
            setPadding(40, 80, 48, 32)
            setOnClickListener { finish() }
        }
        root.addView(
            closeButton,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP or Gravity.END,
            ),
        )

        setContentView(root)
    }
}

private class LockGestureCanvasView(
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
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.parseColor("#88CA5689")
        style = Paint.Style.STROKE
        strokeWidth = 10f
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
        canvas.drawPath(path, paint)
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
