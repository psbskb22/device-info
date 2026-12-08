package com.psbskb.deviceinfo

import android.app.ActivityManager
import android.content.Context
import android.os.Debug
import android.os.Environment
import android.os.Process
import android.os.StatFs
import java.io.File

/**
 * Reads CPU, GPU, memory, storage and app usage for the usage tab, as the map
 * lib/app/modules/home/stores/usage.dart describes.
 *
 * Android keeps a good deal of this from apps: the system-wide CPU load
 * (/proc/stat) since Android 8, the GPU load on most devices, and every
 * process but the app's own. What cannot be read is left out.
 */
class UsageReader(private val context: Context) {
    /** Reads files and asks the system, so call it off the main thread. */
    fun read(): Map<String, Any?> {
        val info = HashMap<String, Any?>()
        readCpuTimes()?.let { (busy, total) ->
            info["cpuBusy"] = busy
            info["cpuTotal"] = total
        }
        readCpuFrequencyMhz()?.let { info["cpuFrequencyMhz"] = it }
        readGpuPercent()?.let { info["gpuPercent"] = it }

        val memory = ActivityManager.MemoryInfo()
        (context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager)
            .getMemoryInfo(memory)
        info["memoryTotalBytes"] = memory.totalMem
        info["memoryAvailableBytes"] = memory.availMem

        runCatching { StatFs(Environment.getDataDirectory().path) }.getOrNull()?.let {
            info["volumes"] = listOf(
                mapOf("totalBytes" to it.totalBytes, "freeBytes" to it.availableBytes),
            )
        }

        info["processes"] = listOf(
            mapOf(
                "pid" to Process.myPid(),
                "name" to context.applicationInfo.loadLabel(context.packageManager).toString(),
                "cpuMs" to Process.getElapsedCpuTime(),
                // Proportional set size, in kB.
                "memoryBytes" to Debug.getPss() * 1024,
            ),
        )
        info["allProcesses"] = false
        return info
    }

    /**
     * Time all cores spent working and in total since boot, from the first
     * line of /proc/stat: "cpu user nice system idle iowait irq softirq
     * steal". Null from Android 8 on, where apps may not read the file.
     */
    private fun readCpuTimes(): Pair<Long, Long>? = runCatching {
        val fields = File("/proc/stat").useLines { it.first() }
            .split(' ')
            .filter { it.isNotEmpty() }
        if (fields.firstOrNull() != "cpu" || fields.size < 5) return@runCatching null
        val times = fields.drop(1).take(8).map { it.toLong() }
        val total = times.sum()
        val idle = times[3] + (times.getOrNull(4) ?: 0)
        Pair(total - idle, total)
    }.getOrNull()

    /** The average clock speed of the cores that are on, in MHz. */
    private fun readCpuFrequencyMhz(): Int? {
        val speeds = (0 until Runtime.getRuntime().availableProcessors()).mapNotNull { core ->
            readLong("/sys/devices/system/cpu/cpu$core/cpufreq/scaling_cur_freq")
        }
        return if (speeds.isEmpty()) null else (speeds.average() / 1000).toInt()
    }

    /**
     * The GPU load, 0-100, on the few devices that let apps read it: Adreno
     * and Mali drivers report it in these files, and most builds deny access.
     */
    private fun readGpuPercent(): Double? {
        for (path in GPU_LOAD_FILES) {
            val percent = readLong(path) ?: continue
            if (percent in 0..100) return percent.toDouble()
        }
        return null
    }

    /** The number a file starts with, or null if it cannot be read. */
    private fun readLong(path: String): Long? = runCatching {
        File(path).readText().trim().takeWhile { it.isDigit() }.toLong()
    }.getOrNull()

    private companion object {
        val GPU_LOAD_FILES = listOf(
            "/sys/class/kgsl/kgsl-3d0/gpu_busy_percentage",
            "/sys/class/misc/mali0/device/utilization",
            "/sys/kernel/gpu/gpu_busy",
        )
    }
}
