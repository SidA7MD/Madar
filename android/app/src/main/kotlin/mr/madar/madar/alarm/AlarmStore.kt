package mr.madar.madar.alarm

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/** One daily alarm, as planned by the Dart side (`planAlarms`). */
data class DailyAlarm(
    val id: Int,
    val title: String,
    val body: String,
    /** Minutes after midnight, local time. */
    val minutes: Int,
    val early: Boolean,
    val payload: String,
    /** Content URI of the chosen alarm sound; empty means the device's alarm tone. */
    val sound: String = "",
) {
    fun toJson(): JSONObject = JSONObject()
        .put("id", id)
        .put("title", title)
        .put("body", body)
        .put("minutes", minutes)
        .put("early", early)
        .put("payload", payload)
        .put("sound", sound)

    companion object {
        fun fromJson(o: JSONObject) = DailyAlarm(
            id = o.getInt("id"),
            title = o.getString("title"),
            body = o.optString("body"),
            minutes = o.getInt("minutes"),
            early = o.optBoolean("early"),
            payload = o.optString("payload"),
            sound = o.optString("sound"),
        )

        fun fromMap(m: Map<*, *>) = DailyAlarm(
            id = (m["id"] as Number).toInt(),
            title = m["title"] as String,
            body = (m["body"] as? String).orEmpty(),
            minutes = (m["minutes"] as Number).toInt(),
            early = m["early"] as? Boolean ?: false,
            payload = (m["payload"] as? String).orEmpty(),
            sound = (m["sound"] as? String).orEmpty(),
        )
    }
}

/**
 * The alarms live natively too, so they can be rescheduled after a reboot or
 * after they ring without starting Flutter.
 */
object AlarmStore {
    private const val PREFS = "madar_alarms"
    private const val KEY_DAILY = "daily"
    private const val KEY_ONE_OFF = "one_off"

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun daily(ctx: Context): List<DailyAlarm> = read(ctx, KEY_DAILY)

    fun saveDaily(ctx: Context, alarms: List<DailyAlarm>) = write(ctx, KEY_DAILY, alarms)

    /** The test alarm: rings once, never repeats. */
    fun oneOff(ctx: Context): DailyAlarm? = read(ctx, KEY_ONE_OFF).firstOrNull()

    fun saveOneOff(ctx: Context, alarm: DailyAlarm?) = write(ctx, KEY_ONE_OFF, listOfNotNull(alarm))

    fun find(ctx: Context, id: Int): DailyAlarm? =
        daily(ctx).firstOrNull { it.id == id } ?: oneOff(ctx)?.takeIf { it.id == id }

    private fun read(ctx: Context, key: String): List<DailyAlarm> {
        val raw = prefs(ctx).getString(key, null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { DailyAlarm.fromJson(arr.getJSONObject(it)) }
        } catch (e: Exception) {
            emptyList()
        }
    }

    private fun write(ctx: Context, key: String, alarms: List<DailyAlarm>) {
        val arr = JSONArray()
        alarms.forEach { arr.put(it.toJson()) }
        prefs(ctx).edit().putString(key, arr.toString()).apply()
    }
}
