#include "usage_reader.h"

#include <windows.h>

#include <pdh.h>
#include <pdhmsg.h>
#include <psapi.h>
#include <tlhelp32.h>

#include <algorithm>
#include <map>
#include <string>
#include <vector>

#include "utils.h"

namespace {

using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;

void Set(EncodableMap* map, const char* key, EncodableValue value) {
  (*map)[EncodableValue(key)] = std::move(value);
}

EncodableValue Int(uint64_t value) {
  return EncodableValue(static_cast<int64_t>(value));
}

// A FILETIME as a count of 100 ns.
uint64_t Ticks(const FILETIME& time) {
  return (static_cast<uint64_t>(time.dwHighDateTime) << 32) |
         time.dwLowDateTime;
}

// Time all cores spent working, and in total, since boot.
void AddCpu(EncodableMap* info) {
  FILETIME idle, kernel, user;
  if (!GetSystemTimes(&idle, &kernel, &user)) {
    return;
  }
  // Kernel time includes idle time.
  const uint64_t total = Ticks(kernel) + Ticks(user);
  Set(info, "cpuBusy", Int(total - Ticks(idle)));
  Set(info, "cpuTotal", Int(total));
}

void AddMemory(EncodableMap* info) {
  MEMORYSTATUSEX status = {};
  status.dwLength = sizeof(status);
  if (!GlobalMemoryStatusEx(&status)) {
    return;
  }
  Set(info, "memoryTotalBytes", Int(status.ullTotalPhys));
  Set(info, "memoryAvailableBytes", Int(status.ullAvailPhys));
}

// The figures a task manager lists under its graphs: what is committed and
// cached, the kernel pools, how many processes, threads and handles there
// are, and how long the system has been up.
void AddSystemStats(EncodableMap* info) {
  PERFORMANCE_INFORMATION performance = {};
  performance.cb = sizeof(performance);
  if (GetPerformanceInfo(&performance, sizeof(performance))) {
    const uint64_t page = performance.PageSize;
    Set(info, "memoryCommittedBytes", Int(performance.CommitTotal * page));
    Set(info, "memoryCommitLimitBytes", Int(performance.CommitLimit * page));
    Set(info, "memoryCachedBytes", Int(performance.SystemCache * page));
    Set(info, "memoryPagedPoolBytes", Int(performance.KernelPaged * page));
    Set(info, "memoryNonPagedPoolBytes",
        Int(performance.KernelNonpaged * page));
    Set(info, "processCount", Int(performance.ProcessCount));
    Set(info, "threadCount", Int(performance.ThreadCount));
    Set(info, "handleCount", Int(performance.HandleCount));
  }
  Set(info, "uptimeSeconds", Int(GetTickCount64() / 1000));
}

// The processor's model and rated speed, as the registry describes the
// first core. They do not change, so they are read once.
void AddCpuDescription(EncodableMap* info) {
  const wchar_t* key =
      L"HARDWARE\\DESCRIPTION\\System\\CentralProcessor\\0";
  wchar_t name[256] = {};
  DWORD name_size = sizeof(name) - sizeof(wchar_t);
  if (RegGetValueW(HKEY_LOCAL_MACHINE, key, L"ProcessorNameString",
                   RRF_RT_REG_SZ, nullptr, name, &name_size) ==
      ERROR_SUCCESS) {
    std::string text = Utf8FromUtf16(name);
    // Some models are padded with spaces.
    const size_t first = text.find_first_not_of(' ');
    const size_t last = text.find_last_not_of(' ');
    if (first != std::string::npos) {
      Set(info, "cpuName", EncodableValue(text.substr(first, last - first + 1)));
    }
  }
  DWORD mhz = 0;
  DWORD mhz_size = sizeof(mhz);
  if (RegGetValueW(HKEY_LOCAL_MACHINE, key, L"~MHz", RRF_RT_REG_DWORD, nullptr,
                   &mhz, &mhz_size) == ERROR_SUCCESS &&
      mhz > 0) {
    Set(info, "cpuBaseMhz", Int(mhz));
  }
}

// The fixed disks, such as "C:".
void AddVolumes(EncodableMap* info) {
  EncodableList volumes;
  const DWORD drives = GetLogicalDrives();
  for (int index = 0; index < 26; index++) {
    if ((drives & (1u << index)) == 0) {
      continue;
    }
    const wchar_t root[] = {static_cast<wchar_t>(L'A' + index), L':', L'\\',
                            L'\0'};
    ULARGE_INTEGER free_bytes, total_bytes;
    if (GetDriveTypeW(root) != DRIVE_FIXED ||
        !GetDiskFreeSpaceExW(root, &free_bytes, &total_bytes, nullptr)) {
      continue;
    }
    EncodableMap volume;
    Set(&volume, "name",
        EncodableValue(std::string{static_cast<char>('A' + index), ':'}));
    Set(&volume, "totalBytes", Int(total_bytes.QuadPart));
    Set(&volume, "freeBytes", Int(free_bytes.QuadPart));
    volumes.emplace_back(std::move(volume));
  }
  Set(info, "volumes", EncodableValue(std::move(volumes)));
}

// Every process Windows lets this one look at, with the CPU time it has used
// and its working set. A few protected system processes are left out.
void AddProcesses(EncodableMap* info) {
  HANDLE snapshot = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if (snapshot == INVALID_HANDLE_VALUE) {
    return;
  }
  EncodableList processes;
  PROCESSENTRY32W entry = {};
  entry.dwSize = sizeof(entry);
  for (BOOL more = Process32FirstW(snapshot, &entry); more;
       more = Process32NextW(snapshot, &entry)) {
    if (entry.th32ProcessID == 0) {
      continue;  // The idle process.
    }
    HANDLE process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE,
                                 entry.th32ProcessID);
    if (process == nullptr) {
      continue;
    }
    FILETIME created, exited, kernel, user;
    PROCESS_MEMORY_COUNTERS memory = {};
    memory.cb = sizeof(memory);
    if (GetProcessTimes(process, &created, &exited, &kernel, &user) &&
        GetProcessMemoryInfo(process, &memory, sizeof(memory))) {
      std::string name = Utf8FromUtf16(entry.szExeFile);
      const std::string suffix = ".exe";
      if (name.size() > suffix.size() &&
          _stricmp(name.c_str() + name.size() - suffix.size(),
                   suffix.c_str()) == 0) {
        name.erase(name.size() - suffix.size());
      }
      EncodableMap item;
      Set(&item, "pid", Int(entry.th32ProcessID));
      Set(&item, "name", EncodableValue(name));
      Set(&item, "cpuMs", Int((Ticks(kernel) + Ticks(user)) / 10000));
      Set(&item, "memoryBytes", Int(memory.WorkingSetSize));
      processes.emplace_back(std::move(item));
    }
    CloseHandle(process);
  }
  CloseHandle(snapshot);
  Set(info, "processes", EncodableValue(std::move(processes)));
  Set(info, "allProcesses", EncodableValue(true));
}

}  // namespace

UsageReader::UsageReader() {
  AddCpuDescription(&cpu_description_);
  PDH_HQUERY query = nullptr;
  PDH_HCOUNTER counter = nullptr;
  if (PdhOpenQueryW(nullptr, 0, &query) != ERROR_SUCCESS) {
    return;
  }
  // One instance per process and GPU engine; the same counters Task Manager
  // reads.
  if (PdhAddEnglishCounterW(query,
                            L"\\GPU Engine(*)\\Utilization Percentage", 0,
                            &counter) != ERROR_SUCCESS) {
    PdhCloseQuery(query);
    return;
  }
  // The first collection only sets the starting point.
  PdhCollectQueryData(query);
  gpu_query_ = query;
  gpu_counter_ = counter;
}

UsageReader::~UsageReader() {
  if (gpu_query_ != nullptr) {
    PdhCloseQuery(gpu_query_);
  }
}

std::optional<double> UsageReader::ReadGpuPercent() {
  if (gpu_query_ == nullptr ||
      PdhCollectQueryData(gpu_query_) != ERROR_SUCCESS) {
    return std::nullopt;
  }
  DWORD size = 0;
  DWORD count = 0;
  if (PdhGetFormattedCounterArrayW(gpu_counter_, PDH_FMT_DOUBLE, &size,
                                   &count, nullptr) != PDH_MORE_DATA) {
    return std::nullopt;
  }
  // |size| is in bytes: the items, then the strings they point to.
  std::vector<uint64_t> buffer(size / sizeof(uint64_t) + 1);
  auto* items = reinterpret_cast<PDH_FMT_COUNTERVALUE_ITEM_W*>(buffer.data());
  if (PdhGetFormattedCounterArrayW(gpu_counter_, PDH_FMT_DOUBLE, &size,
                                   &count, items) != ERROR_SUCCESS) {
    return std::nullopt;
  }

  // Instances are named "pid_1234_luid_0x..._phys_0_eng_0_engtype_3D". Add up
  // the processes on each engine, then take the busiest engine.
  std::map<std::wstring, double> engines;
  for (DWORD i = 0; i < count; i++) {
    const DWORD status = items[i].FmtValue.CStatus;
    if (status != PDH_CSTATUS_VALID_DATA && status != PDH_CSTATUS_NEW_DATA) {
      continue;
    }
    const std::wstring name = items[i].szName;
    const size_t engine = name.find(L"_luid_");
    engines[engine == std::wstring::npos ? name : name.substr(engine)] +=
        items[i].FmtValue.doubleValue;
  }
  if (engines.empty()) {
    return std::nullopt;
  }
  double busiest = 0;
  for (const auto& engine : engines) {
    busiest = std::max(busiest, engine.second);
  }
  return std::min(busiest, 100.0);
}

flutter::EncodableMap UsageReader::Read() {
  std::lock_guard<std::mutex> lock(mutex_);
  EncodableMap info;
  AddCpu(&info);
  if (std::optional<double> gpu = ReadGpuPercent()) {
    Set(&info, "gpuPercent", EncodableValue(*gpu));
  }
  AddMemory(&info);
  AddSystemStats(&info);
  for (const auto& entry : cpu_description_) {
    info[entry.first] = entry.second;
  }
  AddVolumes(&info);
  AddProcesses(&info);
  return info;
}
