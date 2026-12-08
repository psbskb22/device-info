package com.psbskb.deviceinfo

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Process
import java.util.Calendar

/**
 * Reads how long each app has been on screen today, for the usage tab (see
 * lib/api/screen_time_api.dart). Android only shares this once the person
 * turns on "usage access" for the app in the system settings.
 */
class ScreenTimeReader(private val context: Context) {
    /** Whether usage access is turned on for this app. */
    fun hasAccess(): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName,
            )
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName,
            )
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    /**
     * The apps used since midnight, longest first, as maps of "package",
     * "name" and "foregroundMs". Walks the day's usage events, so call it off
     * the main thread. Empty without usage access.
     *
     * The home screen is left out, and so are apps Android does not let this
     * one see (those without a launcher icon).
     */
    @Suppress("DEPRECATION") // The old event names work on every version.
    fun today(): List<Map<String, Any?>> {
        val manager = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val end = System.currentTimeMillis()
        val start = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis

        // Per package: the activities on screen, since when, and the total.
        val showing = HashMap<String, MutableSet<String>>()
        val since = HashMap<String, Long>()
        val total = HashMap<String, Long>()

        val events = manager.queryEvents(start, end) ?: return emptyList()
        val event = UsageEvents.Event()
        while (events.getNextEvent(event)) {
            val name = event.packageName ?: continue
            val activity = event.className ?: ""
            when (event.eventType) {
                UsageEvents.Event.MOVE_TO_FOREGROUND -> {
                    val activities = showing.getOrPut(name) { HashSet() }
                    if (activities.isEmpty()) since[name] = event.timeStamp
                    activities.add(activity)
                }
                UsageEvents.Event.MOVE_TO_BACKGROUND -> {
                    val activities = showing[name]
                    if (activities == null) {
                        // On screen since before midnight.
                        showing[name] = HashSet()
                        total[name] = (total[name] ?: 0) + event.timeStamp - start
                    } else {
                        activities.remove(activity)
                        if (activities.isEmpty()) {
                            since.remove(name)?.let {
                                total[name] = (total[name] ?: 0) + event.timeStamp - it
                            }
                        }
                    }
                }
            }
        }
        // Still on screen, as this app is.
        for ((name, from) in since) {
            total[name] = (total[name] ?: 0) + end - from
        }

        val packages = context.packageManager
        val home = packages.resolveActivity(
            Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME),
            PackageManager.MATCH_DEFAULT_ONLY,
        )?.activityInfo?.packageName
        return total.entries
            .filter { it.value >= 1000 && it.key != home }
            .sortedByDescending { it.value }
            .mapNotNull { (name, time) ->
                val label = runCatching {
                    packages.getApplicationInfo(name, 0).loadLabel(packages).toString()
                }.getOrNull() ?: return@mapNotNull null
                mapOf("package" to name, "name" to label, "foregroundMs" to time)
            }
    }
}
