#include "usage_reader.h"

#include <sys/statvfs.h>
#include <unistd.h>

#include <cstdio>
#include <cstdlib>
#include <cstring>

namespace {

// Reads a whole file, or returns nullptr. Free the result with g_free.
gchar* read_file(const gchar* path) {
  gchar* contents = nullptr;
  if (!g_file_get_contents(path, &contents, nullptr, nullptr)) {
    return nullptr;
  }
  return contents;
}

// Time all cores spent working and in total since boot, from the first line
// of /proc/stat: "cpu user nice system idle iowait irq softirq steal".
void add_cpu(FlValue* info) {
  g_autofree gchar* stat = read_file("/proc/stat");
  if (stat == nullptr) return;
  unsigned long long user = 0, nice = 0, system = 0, idle = 0, iowait = 0,
                     irq = 0, softirq = 0, steal = 0;
  if (sscanf(stat, "cpu %llu %llu %llu %llu %llu %llu %llu %llu", &user,
             &nice, &system, &idle, &iowait, &irq, &softirq, &steal) < 4) {
    return;
  }
  const unsigned long long total =
      user + nice + system + idle + iowait + irq + softirq + steal;
  fl_value_set_string_take(info, "cpuBusy",
                           fl_value_new_int(total - idle - iowait));
  fl_value_set_string_take(info, "cpuTotal", fl_value_new_int(total));
}

// The value of a "Name:   123 kB" line of /proc/meminfo in bytes, or -1.
gint64 meminfo_bytes(const gchar* meminfo, const gchar* name) {
  g_autofree gchar* label = g_strdup_printf("%s:", name);
  for (const gchar* line = meminfo; line != nullptr;) {
    if (g_str_has_prefix(line, label)) {
      return g_ascii_strtoll(line + strlen(label), nullptr, 10) * 1024;
    }
    line = strchr(line, '\n');
    if (line != nullptr) line++;
  }
  return -1;
}

void add_memory(FlValue* info) {
  g_autofree gchar* meminfo = read_file("/proc/meminfo");
  if (meminfo == nullptr) return;
  const gint64 total = meminfo_bytes(meminfo, "MemTotal");
  const gint64 available = meminfo_bytes(meminfo, "MemAvailable");
  if (total <= 0 || available < 0) return;
  fl_value_set_string_take(info, "memoryTotalBytes", fl_value_new_int(total));
  fl_value_set_string_take(info, "memoryAvailableBytes",
                           fl_value_new_int(available));
}

// The busiest graphics card's load, 0-100. AMD's driver reports it as
// /sys/class/drm/card0/device/gpu_busy_percent; Intel's and NVIDIA's do not
// report one in sysfs, so there it is left out.
void add_gpu(FlValue* info) {
  const gchar* root = "/sys/class/drm";
  g_autoptr(GDir) dir = g_dir_open(root, 0, nullptr);
  if (dir == nullptr) return;
  gint64 busiest = -1;
  const gchar* entry;
  while ((entry = g_dir_read_name(dir)) != nullptr) {
    // Cards are "card0"; "card0-HDMI-A-1" and the like are their outputs.
    if (!g_str_has_prefix(entry, "card") || strchr(entry, '-') != nullptr) {
      continue;
    }
    g_autofree gchar* path =
        g_build_filename(root, entry, "device", "gpu_busy_percent", nullptr);
    g_autofree gchar* busy = read_file(path);
    if (busy == nullptr) continue;
    busiest = MAX(busiest, g_ascii_strtoll(busy, nullptr, 10));
  }
  if (busiest >= 0) {
    fl_value_set_string_take(
        info, "gpuPercent",
        fl_value_new_float(static_cast<double>(MIN(busiest, 100))));
  }
}

// The disk the system is on.
void add_volumes(FlValue* info) {
  struct statvfs stats;
  if (statvfs("/", &stats) != 0) return;
  const gint64 block = static_cast<gint64>(stats.f_frsize);
  FlValue* volume = fl_value_new_map();
  fl_value_set_string_take(volume, "totalBytes",
                           fl_value_new_int(block * stats.f_blocks));
  // What is free for ordinary users, without root's reserve.
  fl_value_set_string_take(volume, "freeBytes",
                           fl_value_new_int(block * stats.f_bavail));
  FlValue* volumes = fl_value_new_list();
  fl_value_append_take(volumes, volume);
  fl_value_set_string_take(info, "volumes", volumes);
}

// One process from /proc/<pid>/stat, or nullptr for kernel threads and
// processes that have just gone. The line reads
// "pid (name) state ppid ... utime stime ... rss ...", with utime and stime
// 14th and 15th, in clock ticks, and rss 24th, in pages.
FlValue* read_process(const gchar* pid) {
  g_autofree gchar* path = g_build_filename("/proc", pid, "stat", nullptr);
  g_autofree gchar* stat = read_file(path);
  if (stat == nullptr) return nullptr;

  // The name may itself hold spaces and brackets, so find its outer pair.
  gchar* open = strchr(stat, '(');
  gchar* close = strrchr(stat, ')');
  if (open == nullptr || close == nullptr || close < open) return nullptr;
  *close = '\0';
  const gchar* name = open + 1;

  // What follows the name starts at the 3rd field.
  g_auto(GStrv) fields = g_strsplit(g_strstrip(close + 1), " ", -1);
  if (g_strv_length(fields) < 22) return nullptr;
  const gint64 ticks = g_ascii_strtoll(fields[11], nullptr, 10) +
                       g_ascii_strtoll(fields[12], nullptr, 10);
  const gint64 pages = g_ascii_strtoll(fields[21], nullptr, 10);
  if (pages <= 0) return nullptr;  // A kernel thread.

  const long ticks_per_second = sysconf(_SC_CLK_TCK);
  FlValue* process = fl_value_new_map();
  fl_value_set_string_take(process, "pid",
                           fl_value_new_int(g_ascii_strtoll(pid, nullptr, 10)));
  fl_value_set_string_take(process, "name", fl_value_new_string(name));
  fl_value_set_string_take(
      process, "cpuMs",
      fl_value_new_int(ticks_per_second > 0 ? ticks * 1000 / ticks_per_second
                                            : 0));
  fl_value_set_string_take(process, "memoryBytes",
                           fl_value_new_int(pages * sysconf(_SC_PAGESIZE)));
  return process;
}

void add_processes(FlValue* info) {
  g_autoptr(GDir) dir = g_dir_open("/proc", 0, nullptr);
  if (dir == nullptr) return;
  FlValue* processes = fl_value_new_list();
  const gchar* entry;
  while ((entry = g_dir_read_name(dir)) != nullptr) {
    if (!g_ascii_isdigit(entry[0])) continue;
    FlValue* process = read_process(entry);
    if (process != nullptr) fl_value_append_take(processes, process);
  }
  fl_value_set_string_take(info, "processes", processes);
  fl_value_set_string_take(info, "allProcesses", fl_value_new_bool(TRUE));
}

}  // namespace

FlValue* read_usage() {
  FlValue* info = fl_value_new_map();
  add_cpu(info);
  add_gpu(info);
  add_memory(info);
  add_volumes(info);
  add_processes(info);
  return info;
}
