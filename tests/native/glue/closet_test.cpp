// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// glue/closet.cpp's exports, the whole translation unit built into this test. The game is a fake image: zeroed memory
// as large as the highest address the parts read, at base, with the values each test needs written where the game
// keeps them. No game code runs: a test that would call into the image sets the state that stops the call first.
#pragma comment(lib, "user32")

#include "glue/closet.cpp"

#include <cassert>

using namespace coop::pose;

namespace {
// The fake image, enough for the highest address the parts use (SB's input device byte, 0x14707b56a).
constexpr size_t kFakeSize = 0x7100000;
uintptr_t fake = 0;
template <class T> void poke(uint64_t address, T value) {
  std::memcpy(reinterpret_cast<void *>(fake + (address - coop::game::kImageBase)), &value, sizeof value);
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

// coop_pad hands on the pad's events, 0 when there is none.
void pad_events() {
  assert(coop_pad(nullptr) == 0);
  pad.post(coop::Pad::kSelect);
  assert(coop_pad(nullptr) == coop::Pad::kSelect);
  assert(coop_pad(nullptr) == 0);
}

// The reads out of front (the test's console is not SB's window): at rest, nothing held, no press.
void reads_out_of_front() {
  assert(!game_in_front());
  assert(coop_levels(nullptr) == 1 + 32);      // The right stick's x at rest.
  assert(coop_levels(nullptr) == 1 + 65 + 32); // Its y.
  assert(coop_levels(nullptr) == 1 + 130);     // The left trigger, 0 at rest.
  for (int i = 0; i < 3; ++i)
    coop_levels(nullptr); // Back to the right stick's x.
  assert(coop_levels(nullptr) == 1 + 32);
  assert(coop_padbits(nullptr) == 1);
  assert(coop_keys(nullptr) == 1);
  assert(coop_nav(nullptr) == 1);
  assert(coop_navpress(nullptr) == 1);
  assert(coop_clicks(nullptr) == 1);
  assert(coop_navdrop(nullptr) == 1);
  assert(coop_wheel(nullptr) == 65);
  assert(coop_held(nullptr) == 2); // XInput source out of front.
  pad_slate = true;                // The game's own events are read out of front too.
  assert(coop_held(nullptr) == 0);
  pad_slate = false;
}
} // namespace

int main() {
  fake = reinterpret_cast<uintptr_t>(VirtualAlloc(nullptr, kFakeSize, MEM_RESERVE | MEM_COMMIT, PAGE_READWRITE));
  assert(fake);
  base = fake;
  uidev_answers();
  pad_events();
  reads_out_of_front();
  std::puts("glue_closet_test ok");
  return 0;
}
