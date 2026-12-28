package mr.madar.madar.alarm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import mr.madar.madar.MainActivity
import java.util.Calendar

/**
 * Schedules alarms with [AlarmManager.setAlarmClock]: the most reliable kind.
 * Doze, battery saver and app standby all let alarm clocks through, and the
 * system shows the next one in the status bar.
 */
object AlarmEngine {
    const val EXTRA_ID = "alarm_id"
    const val TEST_ALARM_ID = 9999

    private fun alarmManager(ctx: Context) = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    /** Replaces every scheduled alarm with [alarms]. */
    fun sync(ctx: Context, alarms: List<DailyAlarm>) {
        AlarmStore.daily(ctx).forEach { cancel(ctx, it.id) }
        AlarmStore.saveDaily(ctx, alarms)
        alarms.forEach { schedule(ctx, it) }
    }

    /** After a reboot, an app update or a clock change. */
    fun rescheduleAll(ctx: Context) {
        AlarmStore.daily(ctx).forEach { schedule(ctx, it) }
        AlarmStore.oneOff(ctx)?.let { schedule(ctx, it, oneOffAt(ctx)) }
    }

    fun cancelAll(ctx: Context) {
        AlarmStore.daily(ctx).forEach { cancel(ctx, it.id) }
        AlarmStore.saveDaily(ctx, emptyList())
        cancel(ctx, TEST_ALARM_ID)
        AlarmStore.saveOneOff(ctx, null)
    }

    fun scheduleTest(ctx: Context, title: String, body: String, sound: String = ""): Long {
        val at = System.currentTimeMillis() + 60_000
        val alarm = DailyAlarm(TEST_ALARM_ID, title, body, -1, false, "0|0", sound)
        AlarmStore.saveOneOff(ctx, alarm)
        ctx.getSharedPreferences("madar_alarms", Context.MODE_PRIVATE).edit().putLong("one_off_at", at).apply()
        schedule(ctx, alarm, at)
        return at
    }

    private fun oneOffAt(ctx: Context): Long =
        ctx.getSharedPreferences("madar_alarms", Context.MODE_PRIVATE).getLong("one_off_at", 0)

    /** Called when an alarm has rung: daily alarms go again tomorrow. */
    fun onRang(ctx: Context, id: Int) {
        if (id == TEST_ALARM_ID) {
            AlarmStore.saveOneOff(ctx, null)
            return
        }
        AlarmStore.daily(ctx).firstOrNull { it.id == id }?.let {
            // A minute later so the alarm that is ringing now is not picked again.
            schedule(ctx, it, nextTrigger(it.minutes, System.currentTimeMillis() + 60_000))
        }
    }

    fun schedule(ctx: Context, alarm: DailyAlarm, at: Long = nextTrigger(alarm.minutes, System.currentTimeMillis())) {
        if (at <= System.currentTimeMillis()) return
        val am = alarmManager(ctx)
        val operation = operation(ctx, alarm.id)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !am.canScheduleExactAlarms()) {
            // Android 12 without the permission: still fire, maybe a little late.
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, operation)
            return
        }
        am.setAlarmClock(AlarmManager.AlarmClockInfo(at, showIntent(ctx)), operation)
    }

    private fun cancel(ctx: Context, id: Int) = alarmManager(ctx).cancel(operation(ctx, id))

    /** Next local time at [minutes] after midnight, strictly after [now]. */
    fun nextTrigger(minutes: Int, now: Long): Long {
        val c = Calendar.getInstance().apply {
            timeInMillis = now
            set(Calendar.HOUR_OF_DAY, minutes / 60)
            set(Calendar.MINUTE, minutes % 60)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        if (c.timeInMillis <= now) c.add(Calendar.DAY_OF_YEAR, 1)
        return c.timeInMillis
    }

    private fun operation(ctx: Context, id: Int): PendingIntent = PendingIntent.getBroadcast(
        ctx,
        id,
        Intent(ctx, AlarmReceiver::class.java).putExtra(EXTRA_ID, id),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun showIntent(ctx: Context): PendingIntent = PendingIntent.getActivity(
        ctx,
        0,
        Intent(ctx, MainActivity::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}
