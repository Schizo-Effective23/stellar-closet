// Stellar Closet's adapted copy of Stellar Blade Online's native/src/game/pilot.h:1062-1110, 1141-1147, 2213-2215, trimmed (MotherSphere, SBO License 1.0 or later).
// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// Trimmed to what closet/sb_equip.h and closet/sb_equip_game.inc use: the world's and the FNamePool's addresses, the
// actor manager's offsets and the FName decode. SBO's pilot.h holds the rest (the enemy stream), which the closet does
// not need. The values are SBO's, for Stellar Blade's Steam build 26123051.
#pragma once

#include <cstddef>
#include <cstdint>

namespace coop::pilot {

// ---- Show paths from the FNamePool (RE7) ----

// The pool (0x147003ac0 in this build): CurrentBlock (u32) at +8, Blocks[8192] (pointers) at +0x10, 0x20000 bytes each.
constexpr uint64_t kPoolCurrentBlock = 0x8, kPoolBlocks = 0x10;
constexpr uint32_t kPoolBlockCount = 8192, kBlockBytes = 0x20000;
// One FName (comparison index, number) as text into out (cap bytes, NUL-terminated), straight from the pool: entry =
// Blocks[index >> 16] + (index & 0xffff) * 2, a u16 header (length hdr >> 6, wide hdr & 1), then its characters. A
// number n > 0 appends "_" + (n - 1). False, len 0, on an unreadable read, a block past the pool's or its current one,
// a null block, an entry that runs past its block, an empty name, a character outside ASCII 1 to 127 (it could never
// pass path_ok), or an out too small. read as a Game's: on the game thread the capture's plain read under the pilot
// latch, not safe_read (design 3.4 step 8 asks for it, but ReadProcessMemory costs a wineserver round trip a read and
// these reads stay inside a block at or below CurrentBlock, never freed). No engine call, no allocation.
template <class Read>
bool fname(Read &&read, uint64_t pool, uint32_t index, uint32_t number, char *out, size_t cap, size_t &len) {
  len = 0;
  const uint32_t block = index >> 16, offset = index & 0xffff;
  uint32_t current = 0;
  uint64_t base = 0;
  uint16_t header = 0;
  if (block >= kPoolBlockCount || !read(pool + kPoolCurrentBlock, &current, sizeof current) || block > current ||
      !read(pool + kPoolBlocks + 8ull * block, &base, sizeof base) || !base ||
      !read(base + 2ull * offset, &header, sizeof header))
    return false;
  const size_t n = header >> 6, bytes = header & 1 ? 2 * n : n;
  uint8_t raw[2 * 1023];
  if (!n || 2ull * offset + 2 + bytes > kBlockBytes || n >= cap || !read(base + 2ull * offset + 2, raw, bytes))
    return false;
  for (size_t k = 0; k < n; ++k) {
    const unsigned c = header & 1 ? raw[2 * k] | unsigned(raw[2 * k + 1]) << 8 : raw[k];
    if (!c || c > 0x7f)
      return false;
    out[k] = char(c);
  }
  size_t at = n;
  if (number) {
    char digits[10];
    size_t d = 0;
    for (uint32_t v = number - 1; d == 0 || v; v /= 10)
      digits[d++] = char('0' + v % 10);
    if (at + 1 + d >= cap)
      return false;
    out[at++] = '_';
    while (d)
      out[at++] = digits[--d];
  }
  out[at] = 0;
  len = at;
  return true;
}

// The world (FUN_141a98b50's singleton) and the FNamePool, read as globals, never through their getters.
constexpr uint64_t kWorldAt = 0x1470373d0, kNamePool = 0x147003ac0;
// The world's actor manager (FUN_141aae0d0 searches it at +0xc8): its FSBActor array, their count and the local
// player's index, as SB finds its own EVE.
constexpr size_t kActorManager = 0xc8, kActorArray = 0x28, kActorCount = 0x30, kLocalIndex = 0x3c;

} // namespace coop::pilot
