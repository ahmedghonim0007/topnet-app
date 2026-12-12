package com.ghonim.topnet

import android.app.AppOpsManager
import android.app.usage.NetworkStats
import android.app.usage.NetworkStatsManager
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Process
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * استهلاك النت من نظام أندرويد نفسه: إجمالي الواي فاي لكل تطبيق ولكل الموبايل.
 * محتاج صلاحية «الاستخدام» (PACKAGE_USAGE_STATS) اللي المستخدم بيديها بنفسه.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "com.ghonim.topnet/usage"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasUsagePermission" -> result.success(hasUsageAccess())
                    "openUsageSettings" -> {
                        try {
                            startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("no_settings", e.message, null)
                        }
                    }
                    "wifiBytesSince" -> {
                        val from = call.argument<Number>("fromMs")?.toLong() ?: 0L
                        val to = call.argument<Number>("toMs")?.toLong() ?: System.currentTimeMillis()
                        result.success(wifiTotal(from, to))
                    }
                    "perAppWifiSince" -> {
                        val from = call.argument<Number>("fromMs")?.toLong() ?: 0L
                        val to = call.argument<Number>("toMs")?.toLong() ?: System.currentTimeMillis()
                        result.success(perApp(from, to))
                    }
                    "wifiInfo" -> result.success(wifiInfo())
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasUsageAccess(): Boolean {
        return try {
            val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                appOps.unsafeCheckOpNoThrow(
                    AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName
                )
            } else {
                @Suppress("DEPRECATION")
                appOps.checkOpNoThrow(
                    AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName
                )
            }
            mode == AppOpsManager.MODE_ALLOWED
        } catch (e: Exception) {
            false
        }
    }

    private fun statsManager(): NetworkStatsManager? =
        getSystemService(Context.NETWORK_STATS_SERVICE) as? NetworkStatsManager

    private fun wifiTotal(from: Long, to: Long): Long {
        val sm = statsManager() ?: return 0L
        return try {
            @Suppress("DEPRECATION")
            val bucket = sm.querySummaryForDevice(ConnectivityManager.TYPE_WIFI, null, from, to)
            bucket.rxBytes + bucket.txBytes
        } catch (e: Exception) {
            0L
        }
    }

    private fun perApp(from: Long, to: Long): List<Map<String, Any>> {
        val sm = statsManager() ?: return emptyList()
        val pm = packageManager
        val acc = HashMap<Int, Long>()
        try {
            @Suppress("DEPRECATION")
            val stats = sm.querySummary(ConnectivityManager.TYPE_WIFI, null, from, to)
            while (stats.hasNextBucket()) {
                val bucket = NetworkStats.Bucket()
                stats.getNextBucket(bucket)
                acc[bucket.uid] = (acc[bucket.uid] ?: 0L) + bucket.rxBytes + bucket.txBytes
            }
            stats.close()
        } catch (e: Exception) {
            return emptyList()
        }
        val out = ArrayList<Map<String, Any>>()
        for ((uid, bytes) in acc) {
            if (bytes <= 0L) continue
            val pkgs = pm.getPackagesForUid(uid) ?: continue
            if (pkgs.isEmpty()) continue
            val pkg = pkgs[0]
            val label = try {
                pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0)).toString()
            } catch (e: Exception) {
                pkg
            }
            out.add(mapOf("package" to pkg, "label" to label, "bytes" to bytes))
        }
        out.sortByDescending { (it["bytes"] as Long) }
        return out
    }

    private fun wifiInfo(): Map<String, Any>? {
        return try {
            val wm = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
            val info = wm.connectionInfo
            mapOf(
                "linkSpeedMbps" to info.linkSpeed,
                "rssi" to info.rssi,
                "ssid" to ""
            )
        } catch (e: Exception) {
            null
        }
    }
}
