// Stellar Closet's adapted copy of Stellar Blade Online's native/src/glue/tick.cpp:310-327, 503-745, 823-824 and glue/tick/worker.inc:312-320, 583, 611-616 (MotherSphere, SBO License 1.0 or later).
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

#include "game/memory.h"
#include "ui/pad.h"
#include "ui/pause_tab.h"
#include "closet/keys.h"
#include "closet/equip_hold.h"
#include "closet/pause_open.h"
#include "closet/sb_equip.h"

#include "glue/shared.inc"
#include "ui/pause_tab_game.inc"
#include "closet/pause_open_game.inc" // After the pause tab's part: pause_tab_menu, ui_reads.
#include "closet/equip_hold_game.inc" // After shared.inc: swap_slot, Filter.
#include "closet/sb_equip_game.inc"   // After shared.inc: fault_filter.
#include "ui/pad_game.inc"
#include "ui/pad_worker.inc" // After pad_game.inc: its hooks and pad_keys.
#include "closet/wheel_game.inc"

namespace coop::pose {
namespace {
// Parts of the synced files that Stellar Closet does not call. SBO's Online tab (pause_tab_input, pause_tab_close,
// pause_tab_enter) and its coop off (pad_hook_undo) are not here. The others wait for the exports that call them.
// Taking their addresses keeps -Wunused-function on for everything else.
[[maybe_unused]] const void *const kNotCalled[] = {
    reinterpret_cast<const void *>(&pause_tab_input), reinterpret_cast<const void *>(&pause_tab_close),
    reinterpret_cast<const void *>(&pause_tab_enter), reinterpret_cast<const void *>(&pad_hook_undo),
    reinterpret_cast<const void *>(&pause_tab_tab),   reinterpret_cast<const void *>(&pause_open_equip),
    reinterpret_cast<const void *>(&equip_hold_tick), reinterpret_cast<const void *>(&sb_equip_next),
    reinterpret_cast<const void *>(&poll_pad),        reinterpret_cast<const void *>(&uidev_tick),
    reinterpret_cast<const void *>(&pad_hook_pass)};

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
} // namespace coop::pose

// Called by Lua once at its start, on the game thread (host/native.lua's native_start): the mod folder for
// closet-native.log, the clock and the pin check of the game's build. 1 when the game is the pinned build 26123051,
// 2 when it is not (every part then stays off). Never throws, never waits.
extern "C" __declspec(dllexport) int closet_start(void *) noexcept {
  using namespace coop::pose;
  static int answer = 0;
  if (answer)
    return answer;
  wchar_t path[MAX_PATH];
  const DWORD n = GetModuleFileNameW(reinterpret_cast<HMODULE>(&__ImageBase), path, MAX_PATH);
  const std::wstring dll(path, n && n < MAX_PATH ? n : 0);
  if (const size_t slash = dll.find_last_of(L"\\/"); slash != std::wstring::npos)
    dir = dll.substr(0, slash + 1);
  QueryPerformanceFrequency(&frequency);
  base = reinterpret_cast<uintptr_t>(GetModuleHandleW(nullptr));
  std::string reason;
  if (!pin(reason))
    reason = "fault while reading the exe header";
  pinned = reason.empty();
  game_pinned = pinned;
  say(std::string("start: ") + (pinned ? "pinned build 26123051" : "off: " + reason));
  answer = pinned ? 1 : 2;
  return answer;
}

// The exports below answer "off" until their parts are wired: Lua then treats each part as off.
extern "C" __declspec(dllexport) int closet_tick(void *) noexcept { return 1; }
extern "C" __declspec(dllexport) int closet_uidev(void *) noexcept { return 0; }
extern "C" __declspec(dllexport) int coop_pad(void *) noexcept { return 0; }
extern "C" __declspec(dllexport) int coop_held(void *) noexcept { return 2; }
extern "C" __declspec(dllexport) int coop_padbits(void *) noexcept { return 1; }
extern "C" __declspec(dllexport) int coop_levels(void *) noexcept { return 0; }
extern "C" __declspec(dllexport) int coop_keys(void *) noexcept { return 1; }
extern "C" __declspec(dllexport) int coop_nav(void *) noexcept { return 1; }
extern "C" __declspec(dllexport) int coop_navpress(void *) noexcept { return 1; }
extern "C" __declspec(dllexport) int coop_clicks(void *) noexcept { return 1; }
extern "C" __declspec(dllexport) int coop_navdrop(void *) noexcept { return 1; }
extern "C" __declspec(dllexport) int coop_wheel(void *) noexcept { return 65; }
extern "C" __declspec(dllexport) int coop_equip_hold_off(void *) noexcept { return 2; }
extern "C" __declspec(dllexport) int coop_equip_hold_all(void *) noexcept { return 2; }
extern "C" __declspec(dllexport) int coop_equip_hold_camera(void *) noexcept { return 2; }
extern "C" __declspec(dllexport) int coop_equip_hold_pick(void *) noexcept { return 2; }
extern "C" __declspec(dllexport) int coop_equip_top_on(void *) noexcept { return 2; }
extern "C" __declspec(dllexport) int coop_equip_top_off(void *) noexcept { return 2; }
extern "C" __declspec(dllexport) int coop_equip_top_read(void *) noexcept { return 1; }
extern "C" __declspec(dllexport) int coop_equip_sticks_on(void *) noexcept { return 2; }
extern "C" __declspec(dllexport) int coop_equip_sticks_off(void *) noexcept { return 2; }
extern "C" __declspec(dllexport) int coop_equip_list_close(void *) noexcept { return 2; }
extern "C" __declspec(dllexport) int coop_pause_page(void *) noexcept {
  return static_cast<int>(coop::pause_tab::Tab::off);
}
extern "C" __declspec(dllexport) int coop_pause_open_equip(void *) noexcept {
  return static_cast<int>(coop::pause_open::Open::off);
}
extern "C" __declspec(dllexport) int coop_closet_sb(void *) noexcept { return 0; }
