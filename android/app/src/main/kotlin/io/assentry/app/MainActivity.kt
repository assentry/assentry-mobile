package io.assentry.app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Rings for the Assentry app on Android: a full-screen ringing request over the lock screen
 * (when the person allowed full-screen notifications), else a high-priority notification.
 * Only the app shows it, and only for a ring the Assentry service started.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pendingRing: Map<String, String>? = null
    private var player: MediaPlayer? = null

    private val ringSound: Uri
        get() = Uri.parse("android.resource://$packageName/${R.raw.ring}")

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        takeRing(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        takeRing(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "io.assentry.app/ring")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> { startSound(); result.success(null) }
                "stop" -> { stopSound(); result.success(null) }
                "show" -> {
                    @Suppress("UNCHECKED_CAST")
                    show(call.arguments as Map<String, String>)
                    result.success(null)
                }
                "cancel" -> { manager().cancel(RING_ID); result.success(null) }
                "canFullScreen" -> result.success(
                    if (Build.VERSION.SDK_INT >= 34) manager().canUseFullScreenIntent() else true,
                )
                "openFullScreenSettings" -> {
                    val i = if (Build.VERSION.SDK_INT >= 34) {
                        Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, Uri.parse("package:$packageName"))
                    } else {
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                    }
                    startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    result.success(null)
                }
                "askNotifications" -> {
                    if (Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                    ) {
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
                    }
                    result.success(null)
                }
                "initialRing" -> { result.success(pendingRing); pendingRing = null }
                else -> result.notImplemented()
            }
        }
    }

    private fun manager() = getSystemService(NotificationManager::class.java)

    /** A tap on (or the full-screen opening of) a ring: show over the lock screen, tell Dart. */
    private fun takeRing(intent: Intent?) {
        val kind = intent?.getStringExtra("kind") ?: return
        val ring = mapOf(
            "id" to (intent.getStringExtra("id") ?: ""),
            "kind" to kind,
            "itemId" to (intent.getStringExtra("itemId") ?: ""),
            "title" to (intent.getStringExtra("title") ?: ""),
            "body" to (intent.getStringExtra("body") ?: ""),
            "agentName" to (intent.getStringExtra("agentName") ?: ""),
        )
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        }
        manager().cancel(RING_ID)
        val ch = channel
        if (ch != null) ch.invokeMethod("ringTap", ring) else pendingRing = ring
    }

    private fun show(ring: Map<String, String>) {
        val nm = manager()
        if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(CHANNEL) == null) {
            val c = NotificationChannel(CHANNEL, "Rings", NotificationManager.IMPORTANCE_HIGH)
            c.description = "When an agent is still waiting on you"
            c.setSound(
                ringSound,
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            c.enableVibration(true)
            nm.createNotificationChannel(c)
        }
        val open = Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        for ((k, v) in ring) open.putExtra(k, v)
        val pi = PendingIntent.getActivity(
            this, 0, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        @Suppress("DEPRECATION")
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else Notification.Builder(this)
        b.setSmallIcon(applicationInfo.icon)
            .setContentTitle(ring["title"] ?: "Your agent needs you")
            .setContentText(ring["body"] ?: "")
            .setContentIntent(pi)
            .setFullScreenIntent(pi, true)
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_REMINDER)
        if (Build.VERSION.SDK_INT >= 26) b.setTimeoutAfter(45_000)
        @Suppress("DEPRECATION")
        if (Build.VERSION.SDK_INT < 26) b.setPriority(Notification.PRIORITY_MAX).setSound(ringSound)
        val n = b.build()
        // Keep ringing until it's opened or times out, like a call.
        n.flags = n.flags or Notification.FLAG_INSISTENT
        nm.notify(RING_ID, n)
    }

    private fun startSound() {
        stopSound()
        val p = MediaPlayer()
        p.setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build(),
        )
        p.setDataSource(this, ringSound)
        p.isLooping = true
        p.setOnPreparedListener { it.start() }
        p.prepareAsync()
        player = p
    }

    private fun stopSound() {
        player?.run { if (isPlaying) stop(); release() }
        player = null
    }

    override fun onDestroy() {
        stopSound()
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL = "ring"
        private const val RING_ID = 4711
    }
}
