package com.psbskb.deviceinfo

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    /** The Dart call waiting for the answer to the location permission dialog. */
    private var pendingWifiRequest: MethodChannel.Result? = null

    /** Reads the usage figures off the main thread. */
    private val usageExecutor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // See lib/app/modules/home/stores/connection_reader_native.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CONNECTION_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getConnection" -> result.success(readConnection())
                    else -> result.notImplemented()
                }
            }
        // See lib/api/wifi_access.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIFI_ACCESS_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(wifiAccess(afterRequest = false))
                    "request" -> requestWifiAccess(result)
                    "openAppSettings" -> {
                        startActivity(
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.fromParts("package", packageName, null),
                            ),
                        )
                        result.success(null)
                    }
                    "openLocationSettings" -> {
                        startActivity(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        // See lib/app/modules/home/stores/usage_reader_native.dart.
        val usageReader = UsageReader(applicationContext)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, USAGE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getUsage" -> usageExecutor.execute {
                        val usage = runCatching { usageReader.read() }
                        runOnUiThread {
                            usage.fold(
                                { result.success(it) },
                                { result.error("UNAVAILABLE", it.message, null) },
                            )
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        // See lib/api/screen_time_api.dart.
        val screenTimeReader = ScreenTimeReader(applicationContext)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SCREEN_TIME_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" ->
                        result.success(if (screenTimeReader.hasAccess()) "granted" else "denied")
                    "openSettings" -> {
                        openUsageAccessSettings()
                        result.success(null)
                    }
                    "getToday" -> usageExecutor.execute {
                        val apps = runCatching {
                            if (screenTimeReader.hasAccess()) screenTimeReader.today() else emptyList()
                        }
                        runOnUiThread {
                            apps.fold(
                                { result.success(it) },
                                { result.error("UNAVAILABLE", it.message, null) },
                            )
                        }
                    }
                    else -> result.notImplemented()
                }
            }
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

    /**
     * The transports of the network apps use by default, such as
     * ["wifi"] or ["wifi", "vpn"]; empty when offline.
     */
    private fun readConnection(): List<String> {
        val manager = getSystemService(CONNECTIVITY_SERVICE) as ConnectivityManager
        val capabilities = manager.getNetworkCapabilities(manager.activeNetwork)
            ?: return emptyList()
        val types = buildList {
            if (capabilities.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) add("wifi")
            if (capabilities.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR)) add("mobile")
            if (capabilities.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET)) add("ethernet")
            if (capabilities.hasTransport(NetworkCapabilities.TRANSPORT_VPN)) add("vpn")
            if (capabilities.hasTransport(NetworkCapabilities.TRANSPORT_BLUETOOTH)) add("bluetooth")
        }
        return types.ifEmpty { listOf("other") }
    }

    /**
     * Whether Android will give this app the Wi-Fi name and BSSID: it needs
     * precise location access, and location turned on. One of "granted",
     * "locationOff", "approximate", "denied" or "permanentlyDenied".
     *
     * "permanentlyDenied" is only known straight after a request: before the
     * first one, Android cannot tell it apart from "denied".
     */
    private fun wifiAccess(afterRequest: Boolean): String = when {
        isGranted(Manifest.permission.ACCESS_FINE_LOCATION) ->
            if (isLocationOn()) "granted" else "locationOff"
        isGranted(Manifest.permission.ACCESS_COARSE_LOCATION) -> "approximate"
        afterRequest &&
            !shouldShowRequestPermissionRationale(Manifest.permission.ACCESS_FINE_LOCATION) ->
            "permanentlyDenied"
        else -> "denied"
    }

    private fun requestWifiAccess(result: MethodChannel.Result) {
        if (pendingWifiRequest != null) {
            result.error("BUSY", "A location permission request is already open.", null)
            return
        }
        pendingWifiRequest = result
        // Android 12+ asks for both, and lets the person pick approximate.
        requestPermissions(
            arrayOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.ACCESS_COARSE_LOCATION,
            ),
            WIFI_ACCESS_REQUEST,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != WIFI_ACCESS_REQUEST) return
        pendingWifiRequest?.success(wifiAccess(afterRequest = true))
        pendingWifiRequest = null
    }

    /**
     * Opens the "usage access" switch for this app where Android has a page
     * for one app, and the list of apps otherwise.
     */
    private fun openUsageAccessSettings() {
        val forApp = Intent(
            Settings.ACTION_USAGE_ACCESS_SETTINGS,
            Uri.fromParts("package", packageName, null),
        )
        try {
            startActivity(forApp)
        } catch (_: ActivityNotFoundException) {
            startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
        }
    }

    override fun onDestroy() {
        usageExecutor.shutdown()
        super.onDestroy()
    }

    private fun isGranted(permission: String) =
        checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun isLocationOn(): Boolean {
        val manager = getSystemService(LOCATION_SERVICE) as LocationManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            manager.isLocationEnabled
        } else {
            manager.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
        }
    }

    private companion object {
        const val BATTERY_CHANNEL = "com.psbskb.deviceinfo/battery"
        const val CONNECTION_CHANNEL = "com.psbskb.deviceinfo/connection"
        const val USAGE_CHANNEL = "com.psbskb.deviceinfo/usage"
        const val SCREEN_TIME_CHANNEL = "com.psbskb.deviceinfo/screen_time"
        const val WIFI_ACCESS_CHANNEL = "com.psbskb.deviceinfo/wifi_access"
        const val WIFI_ACCESS_REQUEST = 4201
    }
}
