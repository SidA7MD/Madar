package mr.madar.madar.alarm

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import mr.madar.madar.MainActivity

/**
 * Rings an alarm the way a clock app does: plays the sound itself on the
 * alarm stream (so silent and vibrate modes don't mute it), vibrates, keeps
 * the CPU awake and shows a full-screen alarm over the lock screen.
 */
class AlarmService : Service() {
    companion object {
        const val ACTION_RING = "mr.madar.madar.RING"
        const val ACTION_STOP = "mr.madar.madar.STOP"
        const val EXTRA_ID = "id"
        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
        const val EXTRA_EARLY = "early"
        const val EXTRA_PAYLOAD = "payload"
        const val EXTRA_SOUND = "sound"

        private const val CHANNEL = "madar_ringing_v1"
        private const val NOTIFICATION_ID = 7000
        private const val TAG = "MadarAlarm"

        /** Safety stop so a forgotten alarm does not ring all day. */
        private const val RING_MS = 10 * 60_000L
        private const val EARLY_RING_MS = 30_000L

        /** If the alarm volume is below this share of max, raise it while ringing. */
        private const val MIN_VOLUME_SHARE = 0.7f

        /** Payload of the alarm ringing now, for the Flutter side. */
        @Volatile var ringingPayload: String? = null
            private set

        fun stop(ctx: Context) {
            ctx.startService(Intent(ctx, AlarmService::class.java).setAction(ACTION_STOP))
        }
    }

    private var player: MediaPlayer? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var restoreVolume: Int? = null
    private val handler = Handler(Looper.getMainLooper())
    private val timeout = Runnable { stopRinging() }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_RING -> ring(intent)
            else -> stopRinging()
        }
        return START_NOT_STICKY
    }

    private fun ring(intent: Intent) {
        val title = intent.getStringExtra(EXTRA_TITLE) ?: ""
        val body = intent.getStringExtra(EXTRA_BODY) ?: ""
        val early = intent.getBooleanExtra(EXTRA_EARLY, false)
        val payload = intent.getStringExtra(EXTRA_PAYLOAD) ?: ""
        val sound = intent.getStringExtra(EXTRA_SOUND).orEmpty()

        // Must be called within seconds of startForegroundService.
        val notification = buildNotification(title, body, payload)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        releasePlayback()
        ringingPayload = payload
        acquireWakeLock(if (early) EARLY_RING_MS else RING_MS)
        raiseAlarmVolume()
        play(loop = !early, chosen = sound)
        vibrate(repeat = !early)
        handler.removeCallbacks(timeout)
        handler.postDelayed(timeout, if (early) EARLY_RING_MS else RING_MS)
    }

    private fun buildNotification(title: String, body: String, payload: String): Notification {
        val nm = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && nm.getNotificationChannel(CHANNEL) == null) {
            nm.createNotificationChannel(
                NotificationChannel(CHANNEL, "المنبّه", NotificationManager.IMPORTANCE_HIGH).apply {
                    description = "يظهر أثناء رنين المنبّه"
                    // The service plays the sound; the notification stays silent.
                    setSound(null, null)
                    enableVibration(false)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                },
            )
        }

        val open = PendingIntent.getActivity(
            this,
            1,
            Intent(this, MainActivity::class.java)
                .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                .putExtra(MainActivity.EXTRA_ALARM_PAYLOAD, payload),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val stop = PendingIntent.getService(
            this,
            2,
            Intent(this, AlarmService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this).setPriority(Notification.PRIORITY_MAX)
        }
        return builder
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title)
            .setContentText(body)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setContentIntent(open)
            .setFullScreenIntent(open, true)
            .setDeleteIntent(stop)
            .addAction(Notification.Action.Builder(null, "إيقاف", stop).build())
            .build()
    }

    private fun alarmUri(): Uri? =
        RingtoneManager.getActualDefaultRingtoneUri(this, RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)

    private fun play(loop: Boolean, chosen: String) {
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        // The chosen tone first; if it cannot play (deleted, no access), the device alarm tone.
        val candidates = listOfNotNull(
            chosen.takeIf { it.isNotEmpty() }?.let(Uri::parse),
            alarmUri(),
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE),
        ).distinct()
        for (uri in candidates) {
            try {
                player = MediaPlayer().apply {
                    setAudioAttributes(attrs)
                    setDataSource(this@AlarmService, uri)
                    isLooping = loop
                    if (!loop) setOnCompletionListener { stopRinging() }
                    prepare()
                    start()
                }
                return
            } catch (e: Exception) {
                Log.w(TAG, "Cannot play $uri", e)
                player?.release()
                player = null
            }
        }
    }

    private fun vibrate(repeat: Boolean) {
        val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            getSystemService(VibratorManager::class.java).defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }
        if (!vibrator.hasVibrator()) return
        val pattern = longArrayOf(0, 800, 600)
        val repeatAt = if (repeat) 0 else -1
        when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU -> vibrator.vibrate(
                VibrationEffect.createWaveform(pattern, repeatAt),
                VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM),
            )
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.O -> @Suppress("DEPRECATION") vibrator.vibrate(
                VibrationEffect.createWaveform(pattern, repeatAt),
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build(),
            )
            else -> @Suppress("DEPRECATION") vibrator.vibrate(pattern, repeatAt)
        }
    }

    private fun raiseAlarmVolume() {
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val max = am.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            val current = am.getStreamVolume(AudioManager.STREAM_ALARM)
            val wanted = (max * MIN_VOLUME_SHARE).toInt().coerceAtLeast(1)
            if (current < wanted) {
                restoreVolume = current
                am.setStreamVolume(AudioManager.STREAM_ALARM, wanted, 0)
            }
        } catch (e: SecurityException) {
            // Some Do Not Disturb setups forbid volume changes; play at the current volume.
            Log.w(TAG, "Cannot raise alarm volume", e)
        }
    }

    private fun acquireWakeLock(ms: Long) {
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "madar:alarm").apply {
            acquire(ms + 5_000)
        }
    }

    private fun releasePlayback() {
        handler.removeCallbacks(timeout)
        player?.run {
            try {
                stop()
            } catch (_: IllegalStateException) {
            }
            release()
        }
        player = null
        try {
            val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                getSystemService(VibratorManager::class.java).defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            vibrator.cancel()
        } catch (_: Exception) {
        }
        restoreVolume?.let {
            try {
                (getSystemService(Context.AUDIO_SERVICE) as AudioManager)
                    .setStreamVolume(AudioManager.STREAM_ALARM, it, 0)
            } catch (_: SecurityException) {
            }
        }
        restoreVolume = null
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
    }

    private fun stopRinging() {
        releasePlayback()
        ringingPayload = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    override fun onDestroy() {
        releasePlayback()
        ringingPayload = null
        super.onDestroy()
    }
}
