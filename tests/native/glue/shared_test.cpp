// Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
// SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
// SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
// glue/shared.inc on Windows: say appends one line per call to closet-native.log in dir and writes nothing before dir
// is set; check_build accepts the pinned build's header and code bytes and names each way a fake image differs.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <xinput.h>

#include <atomic>
#include <cassert>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

#include "game/memory.h"
// This test calls say and check_build only. The DLL's own build keeps -Wunused-function for the rest.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#include "glue/shared.inc"
#pragma clang diagnostic pop

using namespace coop::pose;

static std::string read_all(const std::wstring &path) {
  std::string text;
  HANDLE f = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, 0, nullptr);
  if (f == INVALID_HANDLE_VALUE)
    return text;
  char buffer[256];
  DWORD n = 0;
  while (ReadFile(f, buffer, sizeof buffer, &n, nullptr) && n)
    text.append(buffer, n);
  CloseHandle(f);
  return text;
}

static void say_appends() {
  wchar_t tmp[MAX_PATH];
  GetTempPathW(MAX_PATH, tmp);
  const std::wstring folder = std::wstring(tmp) + L"closet_shared_test\\";
  CreateDirectoryW(folder.c_str(), nullptr);
  const std::wstring log = folder + L"closet-native.log";
  DeleteFileW(log.c_str());
  dir.clear();
  say("before");
  assert(GetFileAttributesW(log.c_str()) == INVALID_FILE_ATTRIBUTES);
  dir = folder;
  say("one");
  say("two");
  assert(read_all(log) == "one\r\ntwo\r\n");
  DeleteFileW(log.c_str());
  RemoveDirectoryW(folder.c_str());
  dir.clear();
}

static void pin_checks() {
  std::vector<unsigned char> image(kPinRva + sizeof kPinBytes);
  const uintptr_t b = reinterpret_cast<uintptr_t>(image.data());
  assert(check_build(0) == "no image");
  assert(check_build(b) == "no image");
  image[0] = 'M', image[1] = 'Z';
  const uint32_t nt = 0x100, pe = 0x4550;
  std::memcpy(&image[0x3c], &nt, 4);
  assert(check_build(b) == "no PE header");
  std::memcpy(&image[nt], &pe, 4);
  assert(check_build(b) == "build stamp 00000000 size 00000000");
  std::memcpy(&image[nt + 8], &kTimeDateStamp, 4);
  std::memcpy(&image[nt + 24 + 56], &kSizeOfImage, 4);
  assert(check_build(b) == "code bytes differ");
  std::memcpy(&image[kPinRva], kPinBytes, sizeof kPinBytes);
  assert(check_build(b).empty());
}

int main() {
  say_appends();
  pin_checks();
  std::puts("glue_shared_test ok");
  return 0;
}
