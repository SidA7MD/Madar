package mr.madar.madar

import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import mr.madar.madar.alarm.AlarmEngine
import mr.madar.madar.alarm.AlarmService
import mr.madar.madar.alarm.DailyAlarm

/** Hosts Flutter and the `madar/alarms` channel to the native alarm engine. */
class MainActivity : FlutterActivity() {
    companion object {
        const val EXTRA_ALARM_PAYLOAD = "alarm_payload"
        private const val CHANNEL = "madar/alarms"
        private const val PICK_SOUND = 41
    }

    private var channel: MethodChannel? = null
    private var pendingPick: MethodChannel.Result? = null

    /** Payload of the alarm that opened the app, read once by Flutter. */
    private var launchPayload: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        launchPayload = intent?.getStringExtra(EXTRA_ALARM_PAYLOAD) ?: AlarmService.ringingPayload
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler { call, result ->
                val ctx = applicationContext
                when (call.method) {
                    "sync" -> {
                        val list = (call.arguments as? List<*>).orEmpty()
                            .filterIsInstance<Map<*, *>>()
                            .map(DailyAlarm::fromMap)
                        AlarmEngine.sync(ctx, list)
                        result.success(null)
                    }
                    "cancelAll" -> {
                        AlarmEngine.cancelAll(ctx)
                        result.success(null)
                    }
                    "scheduleTest" -> {
                        val at = AlarmEngine.scheduleTest(
                            ctx,
                            call.argument<String>("title") ?: "",
                            call.argument<String>("body") ?: "",
                            call.argument<String>("sound") ?: "",
                        )
                        result.success(at)
                    }
                    "stopRinging" -> {
                        AlarmService.stop(ctx)
                        result.success(null)
                    }
                    "launchPayload" -> {
                        result.success(launchPayload)
                        launchPayload = null
                    }
                    "status" -> result.success(status(ctx))
                    "requestBatteryExemption" -> {
                        requestBatteryExemption()
                        result.success(null)
                    }
                    "pickSound" -> pickSound(call.argument<String>("current"), result)
                    "soundTitle" -> result.success(soundTitle(call.argument<String>("uri")))
                    "openFullScreenSettings" -> {
                        openFullScreenSettings()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.getStringExtra(EXTRA_ALARM_PAYLOAD)?.let { channel?.invokeMethod("open", it) }
    }

    /** The system alarm-tone picker: it previews each tone and saves only on OK. */
    private fun pickSound(current: String?, result: MethodChannel.Result) {
        pendingPick?.success(null)
        pendingPick = result
        val default = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
        val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER)
            .putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_ALARM)
            .putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "صوت المنبّه")
            .putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
            .putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
            .putExtra(RingtoneManager.EXTRA_RINGTONE_DEFAULT_URI, default)
            .putExtra(
                RingtoneManager.EXTRA_RINGTONE_EXISTING_URI,
                current?.takeIf { it.isNotEmpty() }?.let(Uri::parse) ?: default,
            )
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, PICK_SOUND)
        } catch (e: Exception) {
            pendingPick = null
            result.success(null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK_SOUND) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pendingPick ?: return
        pendingPick = null
        if (resultCode != RESULT_OK || data == null) {
            result.success(null)
            return
        }
        val uri: Uri? = if (Build.VERSION.SDK_INT >= 33) {
            data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
        }
        // "Default" means: follow whatever alarm tone the phone uses.
        val isDefault = uri == null || uri == RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
        result.success(
            mapOf(
                "uri" to if (isDefault) "" else uri.toString(),
                "title" to if (isDefault) "" else soundTitle(uri.toString()).orEmpty(),
            ),
        )
    }

    private fun soundTitle(uri: String?): String? {
        if (uri.isNullOrEmpty()) return null
        return try {
            RingtoneManager.getRingtone(this, Uri.parse(uri))?.getTitle(this)
        } catch (e: Exception) {
            null
        }
    }

    private fun status(ctx: Context): Map<String, Boolean> {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pm = ctx.getSystemService(Context.POWER_SERVICE) as PowerManager
        val nm = ctx.getSystemService(NotificationManager::class.java)
        return mapOf(
            "exactAlarms" to (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()),
            "fullScreen" to (Build.VERSION.SDK_INT < 34 || nm.canUseFullScreenIntent()),
            "batteryUnrestricted" to pm.isIgnoringBatteryOptimizations(ctx.packageName),
        )
    }

    private fun requestBatteryExemption() {
        val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
            .setData(Uri.parse("package:$packageName"))
        try {
            startActivity(intent)
        } catch (e: Exception) {
            startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        }
    }

    private fun openFullScreenSettings() {
        val intent = if (Build.VERSION.SDK_INT >= 34) {
            Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT).setData(Uri.parse("package:$packageName"))
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).setData(Uri.parse("package:$packageName"))
        }
        try {
            startActivity(intent)
        } catch (e: Exception) {
            startActivity(
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).setData(Uri.parse("package:$packageName")),
            )
        }
    }
}
