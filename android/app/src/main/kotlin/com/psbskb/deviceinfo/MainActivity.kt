package com.psbskb.deviceinfo

import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, BATTERY_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getBatteryInfo" -> {
                        val info = readBatteryInfo()
                        if (info == null) {
                            result.error("UNAVAILABLE", "No battery status is available.", null)
                        } else {
                            result.success(info)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Reads the sticky ACTION_BATTERY_CHANGED broadcast, plus the charge counter
     * from BatteryManager. Values the device does not report are null.
     */
    private fun readBatteryInfo(): Map<String, Any?>? {
        val intent = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
            ?: return null

        val level = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
        val status = intent.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
        val voltage = intent.getIntExtra(BatteryManager.EXTRA_VOLTAGE, -1)
        val health = intent.getIntExtra(
            BatteryManager.EXTRA_HEALTH,
            BatteryManager.BATTERY_HEALTH_UNKNOWN,
        )

        val batteryManager = getSystemService(BATTERY_SERVICE) as BatteryManager
        // Remaining charge in µAh; Int.MIN_VALUE or 0 when unsupported.
        val chargeCounter =
            batteryManager.getIntProperty(BatteryManager.BATTERY_PROPERTY_CHARGE_COUNTER)

        return mapOf(
            "level" to if (level >= 0 && scale > 0) level * 100 / scale else null,
            "health" to healthName(health),
            "voltageMv" to voltage.takeIf { it > 0 },
            // Null when plugged in but not charging, such as when full.
            "isCharging" to when (status) {
                BatteryManager.BATTERY_STATUS_CHARGING -> true
                BatteryManager.BATTERY_STATUS_DISCHARGING -> false
                else -> null
            },
            "chargeCounterUah" to chargeCounter.takeIf { it > 0 },
        )
    }

    private fun healthName(health: Int): String = when (health) {
        BatteryManager.BATTERY_HEALTH_GOOD -> "good"
        BatteryManager.BATTERY_HEALTH_OVERHEAT -> "overheat"
        BatteryManager.BATTERY_HEALTH_DEAD -> "dead"
        BatteryManager.BATTERY_HEALTH_OVER_VOLTAGE -> "over_voltage"
        BatteryManager.BATTERY_HEALTH_UNSPECIFIED_FAILURE -> "unspecified_failure"
        BatteryManager.BATTERY_HEALTH_COLD -> "cold"
        else -> "unknown"
    }

    private companion object {
        const val BATTERY_CHANNEL = "com.psbskb.deviceinfo/battery"
    }
}
