"""Builds and runs every tests/native/**/*_test.cpp with clang++ (C++17, -Wall -Wextra -Werror, -I native/src).

Usage: python -I tools/native_tests.py
The compiler is $CLANGXX, else clang++ on PATH, else C:/Program Files/LLVM/bin/clang++.exe. Each test builds into
build/native-tests/ and runs from the repository root. Exit code 1 when a test fails to build or to pass.
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FLAGS = ['-std=c++17', '-Wall', '-Wextra', '-Werror', '-I', str(ROOT / 'native/src')]


def compiler():
    return (os.environ.get('CLANGXX') or shutil.which('clang++') or
            str(Path('C:/Program Files/LLVM/bin/clang++.exe')))


def main():
    cxx, out = compiler(), ROOT / 'build/native-tests'
    out.mkdir(parents=True, exist_ok=True)
    tests = sorted((ROOT / 'tests/native').rglob('*_test.cpp'))
    if not tests:
        print('no native tests found')
        return 1
    failed = []
    for test in tests:
        name = '_'.join(test.relative_to(ROOT / 'tests/native').with_suffix('').parts)
        exe = out / (name + ('.exe' if os.name == 'nt' else ''))
        built = subprocess.run([cxx, *FLAGS, str(test), '-o', str(exe)], cwd=ROOT, capture_output=True, text=True)
        if built.returncode:
            print(f'BUILD FAIL {name}\n{built.stdout}{built.stderr}')
            failed.append(name)
            continue
        ran = subprocess.run([str(exe)], cwd=ROOT, capture_output=True, text=True)
        print(ran.stdout.rstrip() or name, ran.stderr.rstrip())
        if ran.returncode:
            print(f'FAIL {name} (exit {ran.returncode})')
            failed.append(name)
    print(f'{len(tests) - len(failed)}/{len(tests)} native tests passed')
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main())
