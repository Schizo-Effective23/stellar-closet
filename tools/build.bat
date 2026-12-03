@echo off
rem Builds build\windows\StellarCloset.dll with VS2019 (vcvars64, its CMake and Ninja) and LLVM clang-cl.
rem Run it from any folder: cmd.exe /c tools\build.bat
setlocal
set "VS=C:\Program Files (x86)\Microsoft Visual Studio\2019\Community"
call "%VS%\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 1
set "PATH=%VS%\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin;%VS%\Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja;%PATH%"
cd /d "%~dp0.."
set VER=dev
for /f %%v in ('git describe --tags --always') do set VER=%%v
rem CMake reads the toolchain file on the first configure only and warns when it is passed again.
set TOOLCHAIN=
if not exist build\windows\CMakeCache.txt set TOOLCHAIN=-DCMAKE_TOOLCHAIN_FILE="%CD%\native\clang-cl.cmake"
cmake -S native -B build\windows -G Ninja -DCMAKE_BUILD_TYPE=Release %TOOLCHAIN% -DSTELLARCLOSET_VERSION=%VER% || exit /b 1
cmake --build build\windows || exit /b 1
