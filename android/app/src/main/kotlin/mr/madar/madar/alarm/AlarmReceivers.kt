package mr.madar.madar.alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/** Fired by [AlarmEngine]: start ringing, then schedule tomorrow's alarm. */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(AlarmEngine.EXTRA_ID, -1)
        val alarm = AlarmStore.find(context, id) ?: return
        val service = Intent(context, AlarmService::class.java)
            .setAction(AlarmService.ACTION_RING)
            .putExtra(AlarmService.EXTRA_ID, alarm.id)
            .putExtra(AlarmService.EXTRA_TITLE, alarm.title)
            .putExtra(AlarmService.EXTRA_BODY, alarm.body)
            .putExtra(AlarmService.EXTRA_EARLY, alarm.early)
            .putExtra(AlarmService.EXTRA_PAYLOAD, alarm.payload)
            .putExtra(AlarmService.EXTRA_SOUND, alarm.sound)
        // Alarm clock broadcasts may start a foreground service from the background.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            context.startForegroundService(service)
        } else {
            context.startService(service)
        }
        AlarmEngine.onRang(context, id)
    }
}

/** Restores alarms after a reboot, an app update or a clock or zone change. */
class AlarmRestoreReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        AlarmEngine.rescheduleAll(context)
    }
}
