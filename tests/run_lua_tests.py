"""Runs every tests/lua/**/*_test.lua under Lua 5.4 from the repository root. Run: python -I tests/run_lua_tests.py

Each test runs as a script; a failing check raises, so lua exits non-zero. The mod's Scripts come first on the
require path, then tests/lua/support/ (test-only copies that never ship).
"""
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LUA_PATH = 'mod/StellarCloset/Scripts/?.lua;tests/lua/support/?.lua;;'


def lua54():
    for name in ('lua5.4', 'lua'):
        exe = shutil.which(name)
        if exe:
            v = subprocess.run([exe, '-v'], capture_output=True, text=True)
            if 'Lua 5.4' in v.stdout + v.stderr:
                return exe
    sys.exit('STOP: no Lua 5.4 on PATH (lua5.4 or lua)')


def tests():
    out = []
    for d, _, files in os.walk(os.path.join(ROOT, 'tests', 'lua')):
        out += [os.path.relpath(os.path.join(d, f), ROOT).replace(os.sep, '/') for f in files
                if f.endswith('_test.lua')]
    return sorted(out)


def main():
    exe = lua54()
    env = dict(os.environ, LUA_PATH=LUA_PATH)
    found = tests()
    if not found:
        sys.exit('STOP: no *_test.lua under tests/lua')
    failed = []
    for t in found:
        r = subprocess.run([exe, t], cwd=ROOT, env=env, capture_output=True, text=True, encoding='utf-8',
                           errors='replace')
        if r.returncode != 0:
            failed.append(t)
            print(f'FAIL {t}\n{r.stdout}{r.stderr}')
        else:
            print(f'ok   {t}')
    print(f'{len(found) - len(failed)} of {len(found)} Lua test files pass')
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main())
