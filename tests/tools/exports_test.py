"""Every export the Lua side loads from StellarCloset.dll (host/native.lua's and closet/native.lua's names and each
package.loadlib of the DLL in the closet's other Lua) is in the built DLL, read with llvm-readobj --coff-exports. Skipped when no DLL is built (build
it with cmd.exe /c tools\\build.bat). Run: python -I tests/tools/exports_test.py"""
import os
import re
import shutil
import subprocess
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DLL = os.path.join(ROOT, 'build', 'windows', 'StellarCloset.dll')
SCRIPTS = os.path.join(ROOT, 'mod', 'StellarCloset', 'Scripts')
# An export name as the Lua writes it: a whole quoted string.
NAME = re.compile(r"""['"]((?:sbo|coop|closet)_[a-z_]+)['"]""")


def readobj():
    return (os.environ.get('LLVM_READOBJ') or shutil.which('llvm-readobj') or
            'C:/Program Files/LLVM/bin/llvm-readobj.exe')


def lua_exports():
    names = set()
    for whole in (('host', 'native.lua'), ('closet', 'native.lua')):
        with open(os.path.join(SCRIPTS, *whole), encoding='utf-8') as f:
            names.update(NAME.findall(f.read()))
    for top, _, files in os.walk(os.path.join(SCRIPTS, 'closet')):
        for name in files:
            if name.endswith('.lua'):
                with open(os.path.join(top, name), encoding='utf-8') as f:
                    for line in f:
                        if 'StellarCloset.dll' in line and 'loadlib' in line:
                            names.update(NAME.findall(line))
    return names


def dll_exports(path):
    out = subprocess.run([readobj(), '--coff-exports', path], capture_output=True, text=True, check=True).stdout
    return set(re.findall(r'^\s*Name: (\S+)$', out, re.M))


class ExportsTest(unittest.TestCase):
    def test_lua_names_found(self):
        names = lua_exports()
        self.assertIn('sbo_equip_list_close', names)  # The closet's own load (closet/wiring.lua).
        self.assertIn('closet_start', names)
        self.assertGreaterEqual(len(names), 26)

    @unittest.skipUnless(os.path.exists(DLL), 'no DLL built: run cmd.exe /c tools\\build.bat')
    def test_every_lua_export_is_in_the_dll(self):
        self.assertEqual(sorted(lua_exports() - dll_exports(DLL)), [])


if __name__ == '__main__':
    unittest.main()
