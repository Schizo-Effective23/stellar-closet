// Stellar Closet's adapted copy of Stellar Blade Online's native/src/glue/tick.cpp:316-333, 531-762, 785-790, 804-805, 807, 893-894, glue/tick/worker.inc:318-326, 589, 617-622 and glue/steam.cpp:294-315, 336-397 (MotherSphere, SBO License 1.0 or later).
// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// StellarCloset.dll: the closet's native part, one translation unit. glue/shared.inc holds the helpers SBO's glue
// gives the synced parts. The synced parts (ui/, closet/) follow in SBO's order: a part sees what the parts before it
// declare. Lua (host/native.lua) loads each export by name. Each export is in lua_CFunction's shape with the Lua state
// ignored: its answer is the result count. Exports never throw and never wait.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX // std::min and std::max in ui/pad.h.
#include <windows.h>
#include <xinput.h>

#include <array>
#include <atomic>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

#include "game/memory.h"
#include "ui/pad.h"
#include "ui/pause_tab.h"
#include "closet/keys.h"
#include "closet/equip_hold.h"
#include "closet/pause_open.h"
#include "closet/sb_equip.h"
#include "closet/packs.h"

#include "glue/shared.inc"
#include "ui/pause_tab_game.inc"
#include "closet/pause_open_game.inc" // After the pause tab's part: pause_tab_menu, ui_reads.
#include "closet/equip_hold_game.inc" // After shared.inc: swap_slot, Filter.
#include "closet/sb_equip_game.inc"   // After shared.inc: fault_filter.
#include "ui/pad_game.inc"
#include "ui/pad_worker.inc" // After pad_game.inc: its hooks and pad_keys.
#include "closet/wheel_game.inc"

namespace sbo::pose {
namespace {
// Parts of the synced files that Stellar Closet does not call: SBO's Online tab (pause_tab_input, pause_tab_close,
// pause_tab_enter) and its sbo off (pad_hook_undo). Taking their addresses keeps -Wunused-function on for everything
// else.
[[maybe_unused]] const void *const kNotCalled[] = {
    reinterpret_cast<const void *>(&pause_tab_input), reinterpret_cast<const void *>(&pause_tab_close),
    reinterpret_cast<const void *>(&pause_tab_enter), reinterpret_cast<const void *>(&pad_hook_undo)};

// The CNS pack list for closet/packs.lua, as SBO's log_paks (glue/steam.cpp:311-372) writes it, cut to the closet's
// part: the walk, sbo-cns-packs.txt, the copies of the packs Lua cannot open by path, the stale copies deleted.
constexpr int kWalkDepth = 8;       // Folders below Content\Paks: the engine mounts paks at any depth.
// Files listed at most: a CNS pack is 4 or 5 files (.pak, .ucas, .utoc, .dekcns.json, a sidecar), so kMaxCnsPacks of
// them fit (an install of 1051 packs had 6731 files, past the old cap of 4096).
constexpr size_t kWalkMost = 8 * sbo::kMaxCnsPacks;
std::atomic<bool> packs_done{false}; // Set by the pack thread at its end.
// The files under dir, in folders down to deepest levels below it, most of them at most (SBO's list_saves).
void list_files(const std::wstring &dir, const std::string &prefix, std::vector<sbo::closet::PackFile> &out,
                int depth, int deepest, size_t most) {
  WIN32_FIND_DATAW f;
  HANDLE h = FindFirstFileW((dir + L"\\*").c_str(), &f);
  if (h == INVALID_HANDLE_VALUE)
    return;
  do {
    std::wstring name = f.cFileName;
    if (name == L"." || name == L"..")
      continue;
    if (out.size() >= most)
      break;
    std::string rel = prefix + utf8(name);
    if (f.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
      if (depth < deepest)
        list_files(dir + L"\\" + name, rel + "\\", out, depth + 1, deepest, most);
    } else {
      out.push_back({rel, (uint64_t(f.nFileSizeHigh) << 32) | f.nFileSizeLow,
                     (uint64_t(f.ftLastWriteTime.dwHighDateTime) << 32) | f.ftLastWriteTime.dwLowDateTime});
    }
  } while (FindNextFileW(h, &f));
  FindClose(h);
}
// paks' CNS packs into folder (with its last backslash): the copies first, as the list names them, then
// sbo-cns-packs.txt. A copy reads one byte past kMaxCnsBytes, so Lua still finds a longer pack too long. Copies a
// previous start left past these go: they are numbered from 1, so the first one missing ends them. The packs listed.
size_t pack_walk(const std::wstring &paks, const std::wstring &folder) {
  std::vector<sbo::closet::PackFile> files;
  list_files(paks, "", files, 0, kWalkDepth, kWalkMost);
  const sbo::closet::PackList listed = sbo::closet::pack_list(std::move(files));
  for (const auto &[path, copy] : listed.copies) {
    bool exists = false;
    const std::string json = read_file(paks + L"\\" + wide(path), exists, sbo::kMaxCnsBytes + 1);
    if (!exists || !write_text(folder + wide(copy), json))
      DeleteFileW((folder + wide(copy)).c_str());
  }
  for (size_t stale = listed.copies.size() + 1;
       DeleteFileW((folder + wide(sbo::closet::copy_name(stale))).c_str()) && stale < sbo::kMaxCnsPacks; ++stale)
    continue;
  write_text(folder + L"sbo-cns-packs.txt", listed.text);
  return size_t(std::count(listed.text.begin(), listed.text.end(), '\n'));
}
// The pack thread closet_start starts: SB\Content\Paks beside the exe's SB\Binaries\Win64, into the mod folder.
DWORD WINAPI pack_thread(void *) {
  const uint64_t start = clock_us();
  wchar_t exe[MAX_PATH];
  const DWORD n = GetModuleFileNameW(nullptr, exe, MAX_PATH);
  std::wstring sb(exe, n && n < MAX_PATH ? n : 0);
  for (int up = 0; up < 3; ++up) // The exe's name, Win64, Binaries.
    sb.resize(sb.find_last_of(L"\\/") == std::wstring::npos ? 0 : sb.find_last_of(L"\\/"));
  const size_t packs = sb.empty() ? 0 : pack_walk(sb + L"\\Content\\Paks", dir);
  say("packs: " + std::to_string(packs) + " CNS packs listed in " + std::to_string((clock_us() - start) / 1000) +
      " ms");
  packs_done = true;
  return 0;
}

void pin_inner(std::string &reason) { reason = check_build(base); }
// __try may not hold objects with destructors itself, so the string lives in pin_inner.
bool pin(std::string &reason) {
  __try {
    pin_inner(reason);
    return true;
  } __except (EXCEPTION_EXECUTE_HANDLER) {
    return false;
  }
}
} // namespace
} // namespace sbo::pose

// Called by Lua once at its start, on the game thread (host/native.lua's native_start): the mod folder for
// closet-native.log, the clock, the pin check of the game's build, the pack thread and XInput. 1 when the game is the pinned build 26123051,
// 2 when it is not (every part then stays off). Never throws, never waits.
extern "C" __declspec(dllexport) int closet_start(void *) noexcept {
  using namespace sbo::pose;
  static int answer = 0;
  if (answer)
    return answer;
  wchar_t path[MAX_PATH];
  const DWORD n = GetModuleFileNameW(reinterpret_cast<HMODULE>(&__ImageBase), path, MAX_PATH);
  const std::wstring dll(path, n && n < MAX_PATH ? n : 0);
  if (const size_t slash = dll.find_last_of(L"\\/"); slash != std::wstring::npos)
    dir = dll.substr(0, slash + 1);
  // Pinned: the hooks and the window subclass point into this DLL. Lua frees what it loaded when its state closes.
  HMODULE self = nullptr;
  GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_PIN,
                     reinterpret_cast<LPCWSTR>(&closet_start), &self);
  QueryPerformanceFrequency(&frequency);
  base = reinterpret_cast<uintptr_t>(GetModuleHandleW(nullptr));
  std::string reason;
  if (!pin(reason))
    reason = "fault while reading the exe header";
  pinned = reason.empty();
  game_pinned = pinned;
  say(std::string("start: ") + (pinned ? "pinned build 26123051" : "off: " + reason));
  // The pack list off the game thread. A list left from a previous run is stale until the thread writes it again.
  DeleteFileW((dir + L"sbo-cns-packs.txt").c_str());
  if (HANDLE thread = CreateThread(nullptr, 0, pack_thread, nullptr, 0, nullptr))
    CloseHandle(thread);
  else {
    say("packs: no thread (error " + std::to_string(GetLastError()) + "): no pack list this run");
    packs_done = true;
  }
  // XInput for sbo_pad, from System32 only: the game's folder can hold another tool's xinput1_3.dll proxy.
  HMODULE xinput = LoadLibraryExW(L"xinput1_4.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
  if (!xinput)
    xinput = LoadLibraryExW(L"xinput9_1_0.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
  if (const FARPROC get = xinput ? GetProcAddress(xinput, "XInputGetState") : nullptr)
    xinput_get = reinterpret_cast<XInputGetStateFn>(reinterpret_cast<void *>(get));
  else {
    pad_seen = kPadMissing;
    say("pad: no XInput in System32: the controller works only through Slate's handler");
  }
  answer = pinned ? 1 : 2;
  return answer;
}

// Called by Lua once per frame on the game thread (host/native.lua's native_tick), in lua_CFunction's shape, the Lua
// state ignored: the equip hold's tick (its slots back after its fault), SB's input device read (its own latch, each
// 250 ms) and the pad hook's install (once a run). Answers 1 + the pack thread's done flag. Never throws, never waits.
extern "C" __declspec(dllexport) int closet_tick(void *) noexcept {
  using namespace sbo::pose;
  equip_hold_tick();
  if (game_pinned && !uidev_faulted)
    uidev_tick();
  pad_hook_pass(); // SBO runs it on its worker; here on the game thread, once pinned.
  return 1 + packs_done;
}
// SB's input device as closet_tick last read it (host/native.lua's uidev, Lua passes 16): 1 + the device byte (1 or 2
// a keyboard, 3 to 6 a pad type), 0 before the first read and after its fault. Never throws, never waits.
extern "C" __declspec(dllexport) int closet_uidev(void *) noexcept {
  const int value = sbo::pose::uidev_value;
  return value < 0 ? 0 : 1 + value;
}

// Called by Lua for each pad event it takes, in lua_CFunction's shape, the Lua state ignored. The event is the result
// count: Lua passes 17 arguments and gets that many of them back, 0 for none or ui/pad.h's event 1 to 17. Polls the
// pads at most once per 8 ms, so Lua can take several events in one frame. Event 12 (SBO's pause menu tabs) and event
// 14 (the D-pad Left tap, ask_pad_closet) are never made here: Stellar Closet has neither. Event 15 (LB + D-pad Left,
// SBO's chat) is made and handed on; the Lua host ignores it. Events 16 and 17 are LT and RT pulled (kSubLeft,
// kSubRight: Mix and Match's subcategory). Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_pad(void *) noexcept {
  using namespace sbo::pose;
  const uint64_t now = GetTickCount64();
  if (now >= pad_next_poll) {
    pad_next_poll = now + kPadPollMs;
    poll_pad(now);
  }
  const int event = pad.next();
  return event >= 0 && event <= 17 ? event : 0;
}
// sbo_held (Lua passes 4): ui/pad.h's dpad_held, 1 while D-pad Left is held alone, 3 while D-pad Right is, 4 while
// both are, 0 when neither. 2 when no window of SB's is in front. Also 2 after each change of focus until the next
// fresh D-pad press.
extern "C" __declspec(dllexport) int sbo_held(void *) noexcept {
  using namespace sbo::pose;
  if (pad_focus.cancels(0) || !game_in_front())
    return 2;
  return sbo::dpad_held(pad.held());
}

// The closet's reads (closet/), in the same shape: the pads' last poll (sbo_pad's), the keyboard and the mouse, never
// the game's memory. Never throw, never wait.
// sbo_padbits (Lua passes 16): 1 + closet/keys.h's pad_bits of the buttons held (1 X, 2 L3, 4 R3, 8 Back); 1 when no
// window of SB's is in front.
extern "C" __declspec(dllexport) int sbo_padbits(void *) noexcept {
  using namespace sbo::pose;
  return 1 + (game_in_front() ? sbo::closet::pad_bits(pad.held()) : 0);
}
// sbo_levels (Lua passes 390): one of six levels a call, in turn: closet/keys.h's pad_level, 1 + 65 * which + the
// level (which 0 the right stick's x, 1 its y, 2 the left trigger, 3 the right one, 4 the left stick's x, 5 its y). A
// stick axis's level is 0 to 64 (32 at rest), a trigger's 0 to 64 (0 at rest); at rest when no window of SB's is in
// front. Called by Lua on the game thread only.
extern "C" __declspec(dllexport) int sbo_levels(void *) noexcept {
  using namespace sbo::pose;
  static int which = 0;
  const int answer = sbo::closet::pad_level(game_in_front() ? pad.read() : sbo::PadState{}, which);
  which = (which + 1) % 6;
  return answer;
}
// sbo_keys (Lua passes 1024): 1 + closet/keys.h's held_keys bits of the keys held now (GetAsyncKeyState): 1 right
// mouse, 2 middle mouse, 4 Shift, 8 I, 16 J, 32 K, 64 L, 128 U, 256 O, 512 left mouse; 1 when no window of SB's is in
// front.
static_assert(sbo::closet::kHeldKeys[0] == VK_RBUTTON && sbo::closet::kHeldKeys[1] == VK_MBUTTON &&
              sbo::closet::kHeldKeys[2] == VK_SHIFT && sbo::closet::kHeldKeys[9] == VK_LBUTTON);
extern "C" __declspec(dllexport) int sbo_keys(void *) noexcept {
  using namespace sbo::pose;
  // GetAsyncKeyState reads the physical buttons: with the buttons swapped, the right (logical) one is VK_LBUTTON and
  // the left one VK_RBUTTON.
  const bool swapped = GetSystemMetrics(SM_SWAPBUTTON) != 0;
  return sbo::closet::held_keys(game_in_front(), [swapped](int vk) {
    if (swapped && (vk == VK_RBUTTON || vk == VK_LBUTTON))
      vk = vk == VK_RBUTTON ? VK_LBUTTON : VK_RBUTTON;
    return (GetAsyncKeyState(vk) & 0x8000) != 0;
  });
}
// sbo_nav (Lua passes 16): closet/keys.h's nav_keys of the keys held now: 1 + 1 up, + 2 down, + 4 left, + 8 right; 1
// when no window of SB's is in front.
static_assert(sbo::closet::kNavUp[0] == VK_UP && sbo::closet::kNavDown[0] == VK_DOWN &&
              sbo::closet::kNavLeft[0] == VK_LEFT && sbo::closet::kNavRight[0] == VK_RIGHT);
extern "C" __declspec(dllexport) int sbo_nav(void *) noexcept {
  using namespace sbo::pose;
  return sbo::closet::nav_keys(game_in_front(), [](int vk) { return (GetAsyncKeyState(vk) & 0x8000) != 0; });
}
// sbo_navpress (Lua passes 290): closet/wheel_game.inc's nav_press_read, 2 + the Up arrow presses + 17 * the Down
// arrow presses since the last call (each 0 to 16, the rest kept); 1 when no window of SB's is in front or while its
// game window could not be subclassed.
extern "C" __declspec(dllexport) int sbo_navpress(void *) noexcept {
  using namespace sbo::pose;
  return nav_press_read(game_in_front());
}
// sbo_clicks (Lua passes 18): closet/wheel_game.inc's click_read, 2 + the left mouse button's presses since the last
// call (0 to 16, the rest kept); 1 when no window of SB's is in front or while its game window could not be subclassed.
extern "C" __declspec(dllexport) int sbo_clicks(void *) noexcept {
  using namespace sbo::pose;
  return click_read(game_in_front());
}
// sbo_navdrop (Lua passes 1): every Up and Down arrow press and left click counted so far forgotten; answers 1.
extern "C" __declspec(dllexport) int sbo_navdrop(void *) noexcept {
  sbo::pose::nav_press_drop();
  return 1;
}
// sbo_wheel (Lua passes 130): closet/wheel_game.inc's wheel_read, 65 + the wheel's whole notches since the last call
// (up positive, -64 to 64); 65 when no window of SB's is in front or while its game window could not be subclassed.
extern "C" __declspec(dllexport) int sbo_wheel(void *) noexcept {
  using namespace sbo::pose;
  return wheel_read(game_in_front());
}

// Called by Lua on the game thread while its closet page shows in SB's Equipment page or Hair Salon, in
// lua_CFunction's shape, the Lua state ignored. One export a level: each sets closet/equip_hold.h's Hold. Lua passes 2
// arguments and gets back 1 when the level is set, 2 when the hold is off (not the pinned build, a slot that held
// another value, or after the hook's fault). Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_equip_hold_off(void *) noexcept {
  return sbo::pose::equip_hold_set(sbo::equip_hold::Hold::off);
}
extern "C" __declspec(dllexport) int sbo_equip_hold_all(void *) noexcept {
  return sbo::pose::equip_hold_set(sbo::equip_hold::Hold::all);
}
extern "C" __declspec(dllexport) int sbo_equip_hold_camera(void *) noexcept {
  return sbo::pose::equip_hold_set(sbo::equip_hold::Hold::camera);
}
extern "C" __declspec(dllexport) int sbo_equip_hold_pick(void *) noexcept {
  return sbo::pose::equip_hold_set(sbo::equip_hold::Hold::pick);
}
// The top hold (closet/equip_hold.h's keeps_top: SB's UI_FaceButton_Top kept and counted while the closet's own sort is
// on): sbo_equip_top_on and _off (Lua passes 2: 1 set, 2 off) and sbo_equip_top_read (Lua passes 18: 2 + the kept
// presses since the last read, 0 to 16, the rest kept; 1 off). Never throw, never wait.
extern "C" __declspec(dllexport) int sbo_equip_top_on(void *) noexcept { return sbo::pose::equip_top_set(true); }
extern "C" __declspec(dllexport) int sbo_equip_top_off(void *) noexcept { return sbo::pose::equip_top_set(false); }
extern "C" __declspec(dllexport) int sbo_equip_top_read(void *) noexcept { return sbo::pose::equip_top_read(); }
// The stick hold (closet/equip_hold.h's pauses_sticks: SB's right stick rotate and zoom paused in the closet camera
// mode): sbo_equip_sticks_on and _off (Lua passes 2: 1 set, 2 off). Never throw, never wait.
extern "C" __declspec(dllexport) int sbo_equip_sticks_on(void *) noexcept { return sbo::pose::equip_sticks_set(true); }
extern "C" __declspec(dllexport) int sbo_equip_sticks_off(void *) noexcept {
  return sbo::pose::equip_sticks_set(false);
}
// SB's list close for Back on the closet's Custom list (closet/equip_hold.h's close_verdict): sbo_equip_list_close
// (Lua passes 2: 1 asked, SB's next Equipment tick closes its list in state 2; 2 off). Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_equip_list_close(void *) noexcept { return sbo::pose::equip_close_ask(); }
// Called by Lua on the game thread while the closet shows (host/native.lua's pause_page), in lua_CFunction's shape, the
// Lua state ignored. Lua passes 13 arguments and gets back the open pause menu's tab, 1 to 10, or ui/pause_tab.h's
// Tab: 11 for another number, 12 when SB has no pause menu open, 13 when the part is off (not the pinned build, or after
// its fault). Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_pause_page(void *) noexcept {
  using namespace sbo::pose;
  return game_pinned && !blocked ? pause_tab_tab() : static_cast<int>(sbo::pause_tab::Tab::off);
}
// Called by Lua on the game thread for `closet menu` (host/native.lua's pause_open_equip): closet/pause_open.h's Open.
// Lua passes 4 arguments and gets back 1 when SB took the request to open the menu on Equipment (it opens at the UI
// manager's next tick), 2 when the menu was already open (now on Equipment), 3 when nothing changed (SB's tab lock, not
// playing, a request waiting, or SB's refusal in a cutscene or photo mode), 4 when the part is off (not the pinned
// build, or after its fault). Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_pause_open_equip(void *) noexcept {
  using namespace sbo::pose;
  return static_cast<int>(game_pinned && !blocked ? pause_open_equip() : sbo::pause_open::Open::off);
}
// Called by Lua on the game thread when the closet takes a preset (host/native.lua's closet_sb). Lua passes 129
// arguments and gets back 1 + the next character of closet/sb_equip.h's text (2 to 128), 1 at its end (the next call
// reads a new text), 0 when the part is off (not the pinned build, or after its fault). Never throws, never waits.
extern "C" __declspec(dllexport) int sbo_closet_sb(void *) noexcept {
  using namespace sbo::pose;
  return game_pinned && !blocked ? sb_equip_next() : 0;
}
