package com.mehedi.learnera

import android.app.*
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.os.*
import android.provider.Settings
import android.view.Gravity
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.NotificationCompat

class LockService : Service() {
    private var overlay: LinearLayout? = null
    private val handler = Handler(Looper.getMainLooper())
    private lateinit var wm: WindowManager

    override fun onBind(intent: Intent?) = null

    override fun onCreate() {
        super.onCreate()
        wm = getSystemService(WINDOW_SERVICE) as WindowManager
        val channel = NotificationChannel("lock", "Learnera Lock", NotificationManager.IMPORTANCE_LOW)
        (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).createNotificationChannel(channel)
        val notif = NotificationCompat.Builder(this, "lock")
            .setContentTitle("Learnera focus lock is on")
            .setContentText("Distracting apps are locked. Keep studying!")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .build()
        startForeground(1, notif)
        handler.post(check)
    }

    private val check = object : Runnable {
        override fun run() {
            val prefs = getSharedPreferences("lock", MODE_PRIVATE)
            val until = prefs.getLong("until", 0)
            if (until <= System.currentTimeMillis()) { hide(); stopSelf(); return }
            val pkgs = prefs.getStringSet("packages", emptySet()) ?: emptySet()
            val fg = foregroundPackage()
            if (fg != null && fg in pkgs) show(fg) else hide()
            handler.postDelayed(this, 800)
        }
    }

    private fun foregroundPackage(): String? {
        val usm = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val end = System.currentTimeMillis()
        val events = usm.queryEvents(end - 5000, end)
        var last: String? = null
        val e = UsageEvents.Event()
        while (events.hasNextEvent()) {
            events.getNextEvent(e)
            if (e.eventType == UsageEvents.Event.ACTIVITY_RESUMED) last = e.packageName
        }
        return last
    }

    private fun show(pkg: String) {
        if (overlay != null || !Settings.canDrawOverlays(this)) return
        val layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#F4F6EE"))
            setPadding(64, 64, 64, 64)
        }
        val title = TextView(this).apply {
            text = "🔒 Locked by Learnera"
            textSize = 26f
            setTextColor(Color.parseColor("#4A5D23"))
            gravity = Gravity.CENTER
        }
        val body = TextView(this).apply {
            text = "\nThis app is locked during your study time.\nGo back and finish your target first."
            textSize = 16f
            gravity = Gravity.CENTER
        }
        layout.addView(title); layout.addView(body)
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        )
        try { wm.addView(layout, params); overlay = layout } catch (_: Exception) {}
    }

    private fun hide() {
        overlay?.let { try { wm.removeView(it) } catch (_: Exception) {} }
        overlay = null
    }

    override fun onDestroy() {
        handler.removeCallbacks(check)
        hide()
        super.onDestroy()
    }
}
