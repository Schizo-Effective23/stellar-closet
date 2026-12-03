# Stellar Closet's adapted copy of Stellar Blade Online's native/CMakeLists.txt (MotherSphere, SBO License 1.0 or later).
# Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
# SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
# SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
cmake_minimum_required(VERSION 3.20)
project(stellar_closet LANGUAGES CXX RC)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded") # No runtime DLL to ship.
add_compile_options(/Brepro "/clang:-ffile-prefix-map=${CMAKE_SOURCE_DIR}=native") # Same bytes from any checkout.
add_link_options(/Brepro)
add_library(StellarCloset SHARED src/glue/closet.cpp src/glue/version.rc)
target_include_directories(StellarCloset PRIVATE src) # Includes name their folder: "closet/keys.h".
set_target_properties(StellarCloset PROPERTIES PREFIX "")
set(STELLARCLOSET_VERSION "dev" CACHE STRING "Version baked into the DLL (tools/build.bat passes git describe)")
target_compile_definitions(StellarCloset PRIVATE STELLARCLOSET_VERSION="${STELLARCLOSET_VERSION}")
