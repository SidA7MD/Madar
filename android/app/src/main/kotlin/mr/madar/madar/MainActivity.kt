package mr.madar.madar

import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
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
    }

    private var channel: MethodChannel? = null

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
