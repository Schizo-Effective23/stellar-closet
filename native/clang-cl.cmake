# Toolchain file for tools/build.bat: LLVM's clang-cl and its tools on Windows, with the MSVC headers and libraries
# that vcvars64.bat puts in the environment.
set(CMAKE_SYSTEM_NAME Windows)
if(NOT LLVM_BIN)
  set(LLVM_BIN "C:/Program Files/LLVM/bin")
endif()
set(CMAKE_C_COMPILER "${LLVM_BIN}/clang-cl.exe")
set(CMAKE_CXX_COMPILER "${LLVM_BIN}/clang-cl.exe")
set(CMAKE_LINKER "${LLVM_BIN}/lld-link.exe")
set(CMAKE_AR "${LLVM_BIN}/llvm-lib.exe")
set(CMAKE_RC_COMPILER "${LLVM_BIN}/llvm-rc.exe")
set(CMAKE_MT "${LLVM_BIN}/llvm-mt.exe")
