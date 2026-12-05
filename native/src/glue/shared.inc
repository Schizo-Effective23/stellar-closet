// Stellar Closet's adapted copy of Stellar Blade Online's shared native helpers, block by block as named below (MotherSphere, SBO License 1.0 or later).
// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// Part of glue/closet.cpp, one translation unit with it. The helpers the synced parts (ui/*.inc, closet/*.inc) take
// from SBO's glue/tick.cpp translation unit. Each block's first comment line names its SBO source. Changed from SBO:
// the DLL's name in fault_where, blocked always false (Stellar Closet has no coop off), safe_read set to rpm at once,
// and say, which is Stellar Closet's own.

// ---- Copy of SBO's native/src/game/dev_panels.h:37-40, 52-55, 70-82 (the client, its UI manager and the guard; Why without the open tests' whys) ----
namespace coop::devinfo {
constexpr uint64_t kClientAt = 0x1470373f8; // The client global, read by its getter FUN_141a987d0.
// The client's UI manager (FUN_141fcaa50 reads it at +0x48), its flow and phase (the client tick FUN_141cd5270
// compares +0xa00 with 2 and +0xb9c with 0xe before it opens a UI).
constexpr uint64_t kManager = 0x48, kFlow = 0xa00, kPhase = 0xb9c;
constexpr int32_t kInGame = 2, kPlaying = 0xe;
constexpr uint64_t kFindUi = 0x141fc93f0; // (manager, type): the open UI entry of that type, or null.
// Why an ask did nothing: no client, no UI manager, the client not in game or not playing (an open only), or the
// game's open returned null.
enum class Why : uint8_t { none, client, manager, flow, phase, game };
// What the game thread read before the calls.
struct Reads {
  uint64_t client = 0, manager = 0;
  int32_t flow = 0, phase = 0;
};
// The first guard that fails, or Why::none. opening: the ask opens a panel (a quest or player ask), not only closes.
inline Why refuse(const Reads &r, bool opening) {
  return !game::plausible(r.client)            ? Why::client
         : !game::plausible(r.manager)         ? Why::manager
         : opening && r.flow != kInGame        ? Why::flow
         : opening && r.phase != kPlaying      ? Why::phase
                                               : Why::none;
}
} // namespace coop::devinfo

namespace coop::pose {

// ---- Copy of SBO's native/src/game/partner/engine.h:24-57 (plain reads, the passed-on codes, the build pin) ----
template <class T> T at(uintptr_t where) {
  T value;
  std::memcpy(&value, reinterpret_cast<const void *>(where), sizeof value);
  return value;
}

// The exception codes the SEH guards pass on instead of latching. UE 4.26's fatal error raises 1
// (FWindowsErrorOutputDevice) or 0x4000 (ReportAssert) for the engine's crash report and exit. A caught stack
// overflow leaves the thread with no guard page. Any other code, an access violation or a C++ throw among them, is
// latched.
constexpr bool passed_on(uint32_t code) { return code == 1 || code == 0x4000 || code == 0xc00000fd; }

// The pinned executable: PE TimeDateStamp, SizeOfImage and 19 code bytes (the sister repository's pin).
constexpr uint32_t kTimeDateStamp = 0x6ad8eff1, kSizeOfImage = 0x15fa3000;
constexpr uint32_t kPinRva = 0x2bfd488;
constexpr unsigned char kPinBytes[19] = {0x0f, 0x57, 0xc0, 0x48, 0x8d, 0x55, 0x90, 0x33, 0xc9, 0x0f,
                                         0x11, 0x45, 0x90, 0xff, 0x15, 0xdd, 0x74, 0x9b, 0x02};

// Empty when the image at base is the pinned build, else why not.
inline std::string check_build(uintptr_t base) {
  if (!base || at<uint16_t>(base) != 0x5a4d) // "MZ"
    return "no image";
  uintptr_t nt = base + at<uint32_t>(base + 0x3c);
  if (at<uint32_t>(nt) != 0x00004550) // "PE\0\0"
    return "no PE header";
  uint32_t stamp = at<uint32_t>(nt + 8), size = at<uint32_t>(nt + 24 + 56); // FileHeader.TimeDateStamp, SizeOfImage
  char text[64];
  if (stamp != kTimeDateStamp || size != kSizeOfImage) {
    std::snprintf(text, sizeof text, "build stamp %08x size %08x", stamp, size);
    return text;
  }
  if (std::memcmp(reinterpret_cast<const void *>(base + kPinRva), kPinBytes, sizeof kPinBytes) != 0)
    return "code bytes differ";
  return {};
}

namespace {

// ---- Copy of SBO's native/src/glue/tick/pose_game_shared.inc:8-9, 13-27, 96, 104-126 ----
uintptr_t base = 0;
// Stellar Closet has no coop off: the synced parts' after-off paths never run.
constexpr bool blocked = false;
// The XInput pads (coop_pad): closet_start loads XInputGetState once, the game thread polls it. pad_seen is the game
// thread's last read: the slots connected as bits, kPadUnread before the first poll, kPadMissing when System32 has no
// XInput.
using XInputGetStateFn = DWORD(WINAPI *)(DWORD, XINPUT_STATE *);
std::atomic<XInputGetStateFn> xinput_get{nullptr};
constexpr int kPadUnread = -1, kPadMissing = -2;
std::atomic<int> pad_seen{kPadUnread};
// Whether coop_pad reads the game's own controller events (pad_game.inc's hooks on Slate's handler) in place of XInput:
// set once the three slots are ours, cleared before they are given back.
std::atomic<bool> pad_slate{false};
// SB's input device as the game thread last read it (pad_game.inc's uidev_tick): -1 before the first read and after
// its latch's fault.
std::atomic<int> uidev_value{-1};
std::atomic<bool> uidev_faulted{false};
std::atomic<uint64_t> uidev_fault_code{0}, uidev_fault_rva{0}, uidev_fault_address{0};
LARGE_INTEGER frequency{}; // closet_start sets it.
uint64_t micros_now(LARGE_INTEGER now) {
  return frequency.QuadPart ? uint64_t(now.QuadPart / frequency.QuadPart * 1000000 +
                                       now.QuadPart % frequency.QuadPart * 1000000 / frequency.QuadPart)
                            : 0;
}
uint64_t clock_us() {
  LARGE_INTEGER now;
  QueryPerformanceCounter(&now);
  return micros_now(now);
}
extern "C" IMAGE_DOS_HEADER __ImageBase; // This DLL.
// A fault's code, offset in this DLL and address into the latch's own fields.
int fault_filter(EXCEPTION_POINTERS *info, std::atomic<uint64_t> &code, std::atomic<uint64_t> &rva,
                 std::atomic<uint64_t> &address) {
  auto *exception = info->ExceptionRecord;
  if (passed_on(exception->ExceptionCode)) // UE's fatal error or a stack overflow: the game's handlers take it.
    return EXCEPTION_CONTINUE_SEARCH;
  code = exception->ExceptionCode;
  rva = reinterpret_cast<uintptr_t>(exception->ExceptionAddress) - reinterpret_cast<uintptr_t>(&__ImageBase);
  if (exception->NumberParameters >= 2) // Access violations: the address read or written.
    address = exception->ExceptionInformation[1];
  return EXCEPTION_EXECUTE_HANDLER;
}

// ---- Copy of SBO's native/src/glue/tick/worker.inc:123-125, 137-141 and game/partner/engine.h:77 ----
// pinned once closet_start's pin check passed; game_pinned the same, for the game thread's parts.
bool pinned = false;
std::atomic<bool> game_pinned{false};
// ReadProcessMemory fails on unmapped memory instead of faulting, and never trips a guard page.
bool rpm(uint64_t address, void *out, size_t n) {
  SIZE_T got = 0;
  return ReadProcessMemory(GetCurrentProcess(), reinterpret_cast<LPCVOID>(address), out, n, &got) && got == n;
}
// n bytes at address into out, false instead of a fault where they are not readable.
bool (*const safe_read)(uint64_t address, void *out, size_t n) = rpm;

// ---- Copy of SBO's native/src/glue/tick/fight_game_shared.inc:30-38 ----
template <class F> F game_function(uint64_t address) {
  return reinterpret_cast<F>(base + (address - game::kImageBase));
}
// A fault (fault_filter's rva) in this DLL's code.
bool fault_in_dll(uint64_t rva) {
  const auto *ours = reinterpret_cast<const IMAGE_NT_HEADERS *>(reinterpret_cast<const char *>(&__ImageBase) +
                                                                __ImageBase.e_lfanew);
  return rva < ours->OptionalHeader.SizeOfImage;
}

// ---- Copy of SBO's native/src/glue/tick/fight_worker_shared.inc:19-56 ----
// Where a fault (fault_filter's rva) was: in an SB call, its address as the decompiles name it; in this DLL, its
// offset; else (ntdll under a game call's heap, say) the address itself.
std::string fault_where(uint64_t rva) {
  const uint64_t at_address = rva + reinterpret_cast<uintptr_t>(&__ImageBase);
  char where[64];
  if (at_address - base < kSizeOfImage)
    std::snprintf(where, sizeof where, "the game at 0x%llx",
                  static_cast<unsigned long long>(at_address - base + game::kImageBase));
  else if (fault_in_dll(rva))
    std::snprintf(where, sizeof where, "StellarCloset.dll+0x%llx", static_cast<unsigned long long>(rva));
  else
    std::snprintf(where, sizeof where, "0x%llx (another module)", static_cast<unsigned long long>(at_address));
  return where;
}
enum class Filter : uint8_t { untried, on, refused, off };
std::string slot_value(uint64_t value) {
  char text[64];
  if (value - base < kSizeOfImage)
    std::snprintf(text, sizeof text, "0x%llx in the game",
                  static_cast<unsigned long long>(value - base + game::kImageBase));
  else
    std::snprintf(text, sizeof text, "0x%llx outside the game", static_cast<unsigned long long>(value));
  return text;
}
// The compare-and-swap of a slot (its address as the decompiles name it) from from to to, its page writable for the
// store only: what the slot held (from when the swap was made), or false when the page's protection would not change.
bool swap_slot(uint64_t at, uint64_t from, uint64_t to, uint64_t &held) {
  void *const slot = reinterpret_cast<void *>(base + (at - game::kImageBase));
  DWORD old = 0;
  if (!VirtualProtect(slot, sizeof(uint64_t), PAGE_READWRITE, &old))
    return false;
  held = static_cast<uint64_t>(InterlockedCompareExchange64(static_cast<volatile LONG64 *>(slot),
                                                            static_cast<LONG64>(to), static_cast<LONG64>(from)));
  VirtualProtect(slot, sizeof(uint64_t), old, &old);
  return true;
}

// ---- Copy of SBO's native/src/glue/tick/freeze_game_shared.inc:13, 17-24 (FName's MakeWithNumber) ----
constexpr uint64_t kMakeName = 0x14293dde0; // FName's MakeWithNumber: (out, view, find type, number).
struct NameView { // FUN_14293dde0's name: its characters, their count, and whether any needs more than 7 bits.
  const wchar_t *text;
  uint32_t len;
  bool wide;
};
using MakeName = uint64_t *(*)(uint64_t *out, const NameView *name, int find_type, uint32_t number);

// ---- Copy of SBO's native/src/glue/tick/debug_game_shared.inc:14, 24-33 (the UI manager's find, ui_reads) ----
using FindUi = void *(*)(void *manager, int32_t type);
// The client and its UI manager, and the guard's reads (devinfo above).
devinfo::Reads ui_reads() {
  devinfo::Reads r;
  r.client = at<uintptr_t>(base + (devinfo::kClientAt - game::kImageBase));
  if (game::plausible(r.client)) {
    r.manager = at<uintptr_t>(r.client + devinfo::kManager);
    r.flow = at<int32_t>(r.client + devinfo::kFlow);
    r.phase = at<int32_t>(r.client + devinfo::kPhase);
  }
  return r;
}

// ---- Copy of SBO's native/src/glue/tick/world_worker_shared.inc:8-12 ----
std::string world_hex(uint64_t value) {
  char text[24];
  std::snprintf(text, sizeof text, "0x%llx", static_cast<unsigned long long>(value));
  return text;
}

// ---- Copy of SBO's native/src/glue/tick/worker.inc:15-31 ----
// At most about max bytes of the file (read on in 4 KB steps while under it).
std::string read_file(const std::wstring &path, bool &exists, size_t max) {
  // Shared for delete too: Lua removes and renames files while another thread may be reading them.
  HANDLE f = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, nullptr,
                         OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  exists = f != INVALID_HANDLE_VALUE;
  if (!exists)
    return {};
  std::string text;
  char buffer[4096];
  DWORD n = 0;
  while (text.size() < max && ReadFile(f, buffer, sizeof buffer, &n, nullptr) && n)
    text.append(buffer, n);
  CloseHandle(f);
  return text;
}

// ---- Copy of SBO's native/src/glue/steam.cpp:59-69 ----
// Binary-safe: a temporary file, then moved over the old one.
bool write_text(const std::wstring &path, const std::string &bytes) {
  auto temp = path + L".tmp";
  HANDLE f = CreateFileW(temp.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (f == INVALID_HANDLE_VALUE)
    return false;
  DWORD n = 0;
  bool ok = WriteFile(f, bytes.data(), static_cast<DWORD>(bytes.size()), &n, nullptr) && n == bytes.size();
  CloseHandle(f);
  return ok && MoveFileExW(temp.c_str(), path.c_str(), MOVEFILE_REPLACE_EXISTING);
}

// ---- Copy of SBO's native/src/glue/steam.cpp:151-166 ----
std::string utf8(const std::wstring &text) {
  if (text.empty())
    return {};
  int n = WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0, nullptr, nullptr);
  std::string out(static_cast<size_t>(n > 0 ? n : 0), '\0');
  if (n > 0)
    WideCharToMultiByte(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), out.data(), n, nullptr, nullptr);
  return out;
}
std::wstring wide(const std::string &text) {
  int n = MultiByteToWideChar(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0);
  std::wstring out(static_cast<size_t>(n > 0 ? n : 0), L'\0');
  if (n > 0)
    MultiByteToWideChar(CP_UTF8, 0, text.data(), static_cast<int>(text.size()), out.data(), n);
  return out;
}

// ---- Stellar Closet's own: say, a line appended to closet-native.log in the mod folder ----
std::wstring dir; // The mod folder with its last backslash, set by closet_start before any say.
void say(const std::string &line) {
  if (dir.empty())
    return;
  HANDLE f = CreateFileW((dir + L"closet-native.log").c_str(), FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE,
                         nullptr, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (f == INVALID_HANDLE_VALUE)
    return;
  const std::string text = line + "\r\n";
  DWORD n = 0;
  WriteFile(f, text.data(), DWORD(text.size()), &n, nullptr);
  CloseHandle(f);
}

} // namespace
} // namespace coop::pose
