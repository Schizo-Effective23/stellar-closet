// Copyright (C) 2026 the Stellar Closet contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// glue/closet.cpp's exports, the whole translation unit built into this test. The game is a fake image: zeroed memory
// as large as the highest address the parts read, at base, with the values each test needs written where the game
// keeps them. No game code runs: a test that would call into the image sets the state that stops the call first.
#pragma comment(lib, "user32")

#include "glue/closet.cpp"

#include <cassert>

using namespace sbo::pose;

namespace {
// The fake image, enough for the highest address the parts use (SB's input device byte, 0x14707b56a).
constexpr size_t kFakeSize = 0x7100000;
uintptr_t fake = 0;
template <class T> void poke(uint64_t address, T value) {
  std::memcpy(reinterpret_cast<void *>(fake + (address - sbo::game::kImageBase)), &value, sizeof value);
}

// closet_uidev: 0 before the first read and after its fault, 1 + the device byte after closet_tick read it.
void uidev_answers() {
  assert(closet_uidev(nullptr) == 0);
  pinned = false; // closet_tick's pad hook install then calls nothing in the fake image.
  game_pinned = true;
  poke<uint8_t>(kUiDeviceAt, 4);
  closet_tick(nullptr);
  assert(closet_uidev(nullptr) == 5);
  uidev_value = -1; // As after its fault.
  assert(closet_uidev(nullptr) == 0);
  game_pinned = false;
}

// sbo_pad hands on the pad's events, 0 when there is none.
void pad_events() {
  assert(sbo_pad(nullptr) == 0);
  pad.post(sbo::Pad::kSelect);
  assert(sbo_pad(nullptr) == sbo::Pad::kSelect);
  assert(sbo_pad(nullptr) == 0);
  pad.post(sbo::Pad::kChat); // Event 15, LB + D-pad Left: handed on, the Lua host ignores it.
  assert(sbo_pad(nullptr) == 15);
  pad.post(sbo::Pad::kSubRight); // Event 17, RT pulled: Mix and Match's next subcategory.
  assert(sbo_pad(nullptr) == 17);
}

// The reads out of front (the test's console is not SB's window): at rest, nothing held, no press.
void reads_out_of_front() {
  assert(!game_in_front());
  assert(sbo_levels(nullptr) == 1 + 32);      // The right stick's x at rest.
  assert(sbo_levels(nullptr) == 1 + 65 + 32); // Its y.
  assert(sbo_levels(nullptr) == 1 + 130);     // The left trigger, 0 at rest.
  for (int i = 0; i < 3; ++i)
    sbo_levels(nullptr); // Back to the right stick's x.
  assert(sbo_levels(nullptr) == 1 + 32);
  assert(sbo_padbits(nullptr) == 1);
  assert(sbo_keys(nullptr) == 1);
  assert(sbo_nav(nullptr) == 1);
  assert(sbo_navpress(nullptr) == 1);
  assert(sbo_clicks(nullptr) == 1);
  assert(sbo_navdrop(nullptr) == 1);
  assert(sbo_wheel(nullptr) == 65);
  assert(sbo_held(nullptr) == 2); // Out of front.
  pad_slate = true;                // The game's own events too: nothing is read out of front.
  assert(sbo_held(nullptr) == 2);
  pad_slate = false;
}

// The equip hold's exports: off before the pin; on the pinned build, the first call swaps both slot 14s (and slot 9 for
// the stick hold and the list close) from SB's functions to the hooks. Each answers set.
void equip_holds() {
  using sbo::equip_hold::kEquipTick;
  using sbo::equip_hold::kSlots;
  assert(sbo_equip_hold_all(nullptr) == 2);
  assert(sbo_equip_top_on(nullptr) == 2);
  assert(sbo_equip_top_read(nullptr) == 1);
  assert(sbo_equip_sticks_on(nullptr) == 2);
  assert(sbo_equip_list_close(nullptr) == 2);
  const auto slot = [](uint64_t at) { return *reinterpret_cast<uint64_t *>(fake + (at - sbo::game::kImageBase)); };
  for (const auto &s : kSlots)
    poke<uint64_t>(s.slot, fake + (s.input - sbo::game::kImageBase));
  poke<uint64_t>(kEquipTick.slot, fake + (kEquipTick.input - sbo::game::kImageBase));
  game_pinned = true;
  assert(sbo_equip_hold_all(nullptr) == 1);
  assert(slot(kSlots[0].slot) == equip_hold_hook(0) && slot(kSlots[1].slot) == equip_hold_hook(1));
  assert(sbo_equip_hold_camera(nullptr) == 1 && sbo_equip_hold_pick(nullptr) == 1);
  assert(sbo_equip_hold_off(nullptr) == 1);
  assert(sbo_equip_top_on(nullptr) == 1);
  assert(sbo_equip_top_read(nullptr) == 2);
  assert(sbo_equip_top_off(nullptr) == 1);
  assert(sbo_equip_sticks_on(nullptr) == 1);
  assert(slot(kEquipTick.slot) == reinterpret_cast<uintptr_t>(&equip_sticks_tick));
  assert(sbo_equip_sticks_off(nullptr) == 1);
  assert(sbo_equip_list_close(nullptr) == 1);
  closet_tick(nullptr); // No fault: the hooks stay.
  assert(slot(kSlots[0].slot) == equip_hold_hook(0));
  game_pinned = false;
}

// The pause menu and SB equip exports: off before the pin; on the pinned build with no client (zeroed image), no pause
// menu open, nothing changed, and the text "none" (no EVE).
void pause_and_sb() {
  assert(sbo_pause_page(nullptr) == 13);
  assert(sbo_pause_open_equip(nullptr) == 4);
  assert(sbo_closet_sb(nullptr) == 0);
  game_pinned = true;
  assert(sbo_pause_page(nullptr) == 12);
  assert(sbo_pause_open_equip(nullptr) == 3);
  std::string text;
  for (int c; (c = sbo_closet_sb(nullptr)) > 1 && text.size() < 200;)
    text += char(c - 1);
  assert(text == "none"); // No world: no EVE actor.
  game_pinned = false;
}
// A folder tree for the pack walk: each folder of path made, then the file with text.
void put(const std::wstring &path, const std::string &text) {
  for (size_t at = path.find(L'\\', 3); at != std::wstring::npos; at = path.find(L'\\', at + 1))
    CreateDirectoryW(path.substr(0, at).c_str(), nullptr);
  assert(write_text(path, text));
}
void remove_tree(const std::wstring &dir) {
  WIN32_FIND_DATAW f;
  HANDLE h = FindFirstFileW((dir + L"\\*").c_str(), &f);
  if (h != INVALID_HANDLE_VALUE) {
    do {
      const std::wstring name = f.cFileName;
      if (name == L"." || name == L"..")
        continue;
      if (f.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY)
        remove_tree(dir + L"\\" + name);
      else
        DeleteFileW((dir + L"\\" + name).c_str());
    } while (FindNextFileW(h, &f));
    FindClose(h);
  }
  RemoveDirectoryW(dir.c_str());
}

// The pack walk on a fake Content\Paks: packs under ~mods only, 8 folders deep at most, a pack with a non-ASCII path
// copied as sbo-cns-pack-1.json, the copies a previous start left past it deleted, the list written; the file cap.
void pack_walks() {
  static_assert(kWalkDepth == 8 && kWalkMost == 32768);
  wchar_t tmp[MAX_PATH];
  GetTempPathW(MAX_PATH, tmp);
  const std::wstring root = std::wstring(tmp) + L"closet_pack_test", paks = root + L"\\paks", mod = root + L"\\mod\\";
  remove_tree(root);
  put(paks + L"\\base.pak", "pak");
  put(paks + L"\\one.dekcns.json", "{0}"); // Not under ~mods.
  put(paks + L"\\~mods\\One.DekCNS.json", "{1}");
  put(paks + L"\\~mods\\x\\é.dekcns.json", "{2}");
  put(paks + L"\\~mods\\d2\\d3\\d4\\d5\\d6\\d7\\d8\\deep8.dekcns.json", "{8}");
  put(paks + L"\\~mods\\d2\\d3\\d4\\d5\\d6\\d7\\d8\\d9\\deep9.dekcns.json", "{9}");
  put(mod + L"sbo-cns-pack-1.json", "old");
  put(mod + L"sbo-cns-pack-2.json", "old");
  put(mod + L"sbo-cns-pack-3.json", "old");
  assert(pack_walk(paks, mod) == 3);
  bool exists = false;
  const std::string list = read_file(mod + L"sbo-cns-packs.txt", exists, 1 << 16);
  assert(exists);
  assert(list.find(" ~mods\\One.DekCNS.json\n") != std::string::npos);
  assert(list.find(" ~mods\\x\\\xc3\xa9.dekcns.json\tsbo-cns-pack-1.json\n") != std::string::npos);
  assert(list.find("deep8.dekcns.json\n") != std::string::npos);
  assert(list.find("deep9") == std::string::npos && list.find("one.dekcns") == std::string::npos);
  assert(read_file(mod + L"sbo-cns-pack-1.json", exists, 64) == "{2}" && exists);
  read_file(mod + L"sbo-cns-pack-2.json", exists, 64);
  assert(!exists);
  read_file(mod + L"sbo-cns-pack-3.json", exists, 64);
  assert(!exists);
  std::vector<sbo::closet::PackFile> files;
  list_files(paks, "", files, 0, kWalkDepth, 2);
  assert(files.size() == 2);
  remove_tree(root);
}

// closet_start (on this test's exe: not the pinned build) starts the pack thread; closet_tick answers 2 once it is done.
void start_and_tick() {
  assert(closet_start(nullptr) == 2);
  assert(closet_start(nullptr) == 2); // Once: the same answer, no second thread.
  int tick = 1;
  for (int i = 0; i < 500 && (tick = closet_tick(nullptr)) == 1; ++i)
    Sleep(10);
  assert(tick == 2);
}
} // namespace

int main() {
  fake = reinterpret_cast<uintptr_t>(VirtualAlloc(nullptr, kFakeSize, MEM_RESERVE | MEM_COMMIT, PAGE_READWRITE));
  assert(fake);
  base = fake;
  uidev_answers();
  pad_events();
  reads_out_of_front();
  equip_holds();
  pause_and_sb();
  pack_walks();
  start_and_tick(); // Last: closet_start sets base to this exe.
  std::puts("glue_closet_test ok");
  return 0;
}
