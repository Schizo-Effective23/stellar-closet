"""tools/sync_from_sbo.py over a fake SBO tree. Run: python -I tests/tools/sync_test.py"""
import hashlib
import io
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stdout, redirect_stderr

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'tools'))
import sync_from_sbo as S  # noqa: E402

PNG = b'\x89PNG\r\n\x1a\n\x00StellarBladeOnline.dll coop closet'

FAKE = {
    'LICENSE': b'SBO LICENSE\nStellarBladeOnline.dll coop closet [SBO][CL]\n',
    'EXCLUDED-PARTIES.md': b'# Excluded parties\nmod/StellarBladeOnline/Scripts/\n',
    'mod/StellarBladeOnline/Scripts/closet/wiring.lua':
        b"local A=require('core.actors')\nlocal P=pcall(require,'closet.thumbs')\n"
        b"local T=require 'ui.text'\nlocal H=require('UEHelpers')\nlocal x=require('ui.text.'..code)\n"
        b"print('[SBO][CL] '..m) package.loadlib(f..'\\\\StellarBladeOnline.dll','x') -- coop closet menu, sbo closet wear\n",
    'mod/StellarBladeOnline/Scripts/closet/thumbs.lua': b'return {}\n',
    'mod/StellarBladeOnline/Scripts/closet/ui/icons/a.png': PNG,
    'mod/StellarBladeOnline/Scripts/closet/compat/Pack.closet.json': b'{"Fits": []}\n',
    'mod/StellarBladeOnline/Scripts/closet/notes.txt': b'not synced\n',
    'mod/StellarBladeOnline/Scripts/core/actors.lua': b"return require('core.keep')\n",
    'mod/StellarBladeOnline/Scripts/core/keep.lua': b'return {}\n',
    'mod/StellarBladeOnline/Scripts/core/unused.lua': b'return {}\n',
    'mod/StellarBladeOnline/Scripts/core/where.lua': b'return {}\n',
    'mod/StellarBladeOnline/Scripts/core/link.lua': b'return {}\n',
    'mod/StellarBladeOnline/Scripts/ui/kit/notice.lua': b'return {}\n',
    'mod/StellarBladeOnline/Scripts/ui/text.lua': b"T['es-MX']=require('ui.text.es-MX')\nreturn T\n",
    'mod/StellarBladeOnline/Scripts/ui/text/es-MX.lua': b'return {}\n',
    'mod/StellarBladeOnline/Scripts/main/loader.lua': b"return {STUB=1}\n",
    'mod/StellarBladeOnline/Scripts/main/boot.lua': b'-- boot\n',
    'tests/lua/closet/wiring_test.lua':
        b"package.path='mod/StellarBladeOnline/Scripts/?.lua;'..package.path\nlocal L=require('main.loader')\n"
        b"eq(p, '[SBO][CL] salon: no grid\\n')\n",
    'tests/lua/closet/off_test.lua': b"require('main.isolation')\n",
    'native/src/closet/keys.h': b'#pragma once\n',
    'tests/native/closet/keys_test.cpp': b'#include "closet/keys.h"\n',
    'docs/closet/closet.md': b'# Closet\n`mod/StellarBladeOnline/Scripts/closet/`\n',
    'docs/closet/cns-import.md': b'# CNS\n',
}
for p in S.NATIVE_FILES + [src for srcs in S.ADAPTED.values() for src in srcs]:
    FAKE.setdefault(p, b'// ' + p.encode() + b'\n')


def git(cwd, *args):
    subprocess.run(['git', '-C', cwd, *args], check=True, capture_output=True)


class SyncTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.sbo = os.path.join(self.tmp, 'sbo')
        self.repo = os.path.join(self.tmp, 'here')
        os.makedirs(self.repo)
        for rel, data in FAKE.items():
            self.put(self.sbo, rel, data)
        git(self.sbo, 'init', '-q')
        git(self.sbo, '-c', 'user.name=t', '-c', 'user.email=t@t', 'add', '-A')
        git(self.sbo, '-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '-m', 'x')
        self.commit = S.sbo_commit(self.sbo)

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def put(self, root, rel, data):
        path = os.path.join(root, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, 'wb') as f:
            f.write(data)

    def get(self, rel):
        with open(os.path.join(self.repo, rel), 'rb') as f:
            return f.read()

    def has(self, rel):
        return os.path.isfile(os.path.join(self.repo, rel))

    def run_tool(self, *extra):
        out, err = io.StringIO(), io.StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            code = S.main(['--sbo', self.sbo, '--repo', self.repo, *extra])
        return code, out.getvalue() + err.getvalue()

    def synced(self):
        code, out = self.run_tool()
        self.assertEqual(code, 0, out)

    def check(self):
        return self.run_tool('--check')

    def test_header_line_per_kind(self):
        self.synced()
        lua = self.get('mod/StellarCloset/Scripts/closet/thumbs.lua').decode()
        self.assertEqual(lua.split('\n')[0],
                         "-- Stellar Closet's copy of Stellar Blade Online's mod/StellarBladeOnline/Scripts/closet/thumbs.lua "
                         f"(MotherSphere, SBO License 1.0 or later), synced from {self.commit} by "
                         "tools/sync_from_sbo.py. Change it in SBO.")
        self.assertEqual(lua.split('\n', 1)[1], 'return {}\n')
        self.assertTrue(self.get('native/src/closet/keys.h').startswith(b"// Stellar Closet's copy of "))
        md = self.get('docs/closet/closet.md').decode().split('\n')[0]
        self.assertTrue(md.startswith("<!-- Stellar Closet's copy of ") and md.endswith(' -->'), md)

    def test_png_byte_equal(self):
        self.synced()
        self.assertEqual(self.get('mod/StellarCloset/Scripts/closet/ui/icons/a.png'), PNG)
        self.assertFalse(self.has('mod/StellarCloset/Scripts/closet/notes.txt'))

    def test_icons_from_sbo_assets(self):
        # SBO keeps the closet's icons in Git LFS under assets/ (StellarBladeOnline/stellar-blade-online#62).
        self.put(self.sbo, S.ICONS_SBO + 'b.png', PNG)
        self.synced()
        self.assertEqual(self.get('mod/StellarCloset/Scripts/closet/ui/icons/b.png'), PNG)

    def test_icon_left_as_lfs_pointer_stops(self):
        self.put(self.sbo, S.ICONS_SBO + 'b.png', S.LFS_POINTER + b'oid sha256:00\nsize 1\n')
        code, out = self.run_tool()
        self.assertEqual(code, 2)
        self.assertIn('git lfs pull', out)

    def test_icon_path_rewritten(self):
        self.put(self.sbo, 'tests/lua/closet/icon_test.lua', ("io.open('" + S.ICONS_SBO + "a.png')\n").encode())
        self.synced()
        t = self.get('tests/lua/closet/icon_test.lua').decode()
        self.assertIn("io.open('mod/StellarCloset/Scripts/closet/ui/icons/a.png')", t)

    def test_compat_sidecar_byte_equal(self):
        self.synced()
        self.assertEqual(self.get('mod/StellarCloset/Scripts/closet/compat/Pack.closet.json'), b'{"Fits": []}\n')

    def test_rewrites(self):
        self.synced()
        w = self.get('mod/StellarCloset/Scripts/closet/wiring.lua').decode()
        self.assertIn("print('[StellarCloset] '..m)", w)
        self.assertIn("\\\\StellarCloset.dll'", w)
        self.assertIn('-- closet menu, closet wear', w)
        self.assertNotIn('StellarCoop', w.split('\n', 1)[1])
        t = self.get('tests/lua/closet/wiring_test.lua').decode()
        self.assertIn("package.path='mod/StellarCloset/Scripts/?.lua;'", t)
        self.assertIn("'[StellarCloset] salon: no grid\\n'", t)

    def test_license_files_byte_equal_both_places(self):
        self.synced()
        for src, dests in S.VERBATIM.items():
            for dest in dests:
                self.assertEqual(hashlib.sha256(self.get(dest)).hexdigest(),
                                 hashlib.sha256(FAKE[src]).hexdigest(), dest)

    def test_require_closure(self):
        self.synced()
        here = 'mod/StellarCloset/Scripts/'
        for rel in ['core/actors.lua', 'core/keep.lua', 'core/where.lua', 'core/link.lua', 'ui/kit/notice.lua',
                    'ui/text.lua', 'ui/text/es-MX.lua', 'closet/thumbs.lua']:
            self.assertTrue(self.has(here + rel), rel)
        for rel in ['core/unused.lua', 'main/loader.lua', 'main/boot.lua']:
            self.assertFalse(self.has(here + rel), rel)

    def test_test_closure_goes_to_support(self):
        self.synced()
        self.assertTrue(self.has('tests/lua/support/main/loader.lua'))
        self.assertFalse(self.has('tests/lua/closet/off_test.lua'))
        self.assertTrue(self.has('tests/lua/closet/wiring_test.lua'))

    def test_missing_module_stops(self):
        self.put(self.sbo, 'mod/StellarBladeOnline/Scripts/closet/thumbs.lua', b"require('core.nothere')\n")
        code, out = self.run_tool()
        self.assertEqual(code, 2)
        self.assertIn('core.nothere', out)

    def test_check_in_step(self):
        self.synced()
        code, out = self.check()
        self.assertEqual(code, 0, out)

    def test_check_before_first_sync(self):
        code, out = self.check()
        self.assertEqual(code, 1)
        self.assertIn('new in SBO: mod/StellarBladeOnline/Scripts/closet/wiring.lua', out)

    def test_drift_changed_in_sbo(self):
        self.synced()
        self.put(self.sbo, 'mod/StellarBladeOnline/Scripts/core/keep.lua', b'return {1}\n')
        code, out = self.check()
        self.assertEqual(code, 1)
        self.assertIn('changed in SBO: mod/StellarBladeOnline/Scripts/core/keep.lua', out)
        self.synced()
        self.assertEqual(self.check()[0], 0)
        self.assertTrue(self.get('mod/StellarCloset/Scripts/core/keep.lua').endswith(b'return {1}\n'))

    def test_drift_changed_here(self):
        self.synced()
        self.put(self.repo, 'LICENSE', FAKE['LICENSE'] + b'x')
        code, out = self.check()
        self.assertEqual(code, 1)
        self.assertIn('changed here: LICENSE', out)

    def test_drift_new_in_sbo(self):
        self.synced()
        self.put(self.sbo, 'native/src/closet/new.h', b'#pragma once\n')
        code, out = self.check()
        self.assertEqual(code, 1)
        self.assertIn('new in SBO: native/src/closet/new.h', out)

    def test_drift_gone_from_sbo(self):
        self.synced()
        os.remove(os.path.join(self.sbo, 'native/src/closet/keys.h'))
        code, out = self.check()
        self.assertEqual(code, 1)
        self.assertIn('gone from SBO: native/src/closet/keys.h', out)
        self.synced()
        self.assertFalse(self.has('native/src/closet/keys.h'))
        self.assertEqual(self.check()[0], 0)

    def test_drift_adapted_source(self):
        self.synced()
        self.put(self.sbo, 'mod/StellarBladeOnline/Scripts/main/boot.lua', b'-- boot 2\n')
        code, out = self.check()
        self.assertEqual(code, 1)
        self.assertIn('SBO changed mod/StellarBladeOnline/Scripts/main/boot.lua: review '
                      'mod/StellarCloset/Scripts/host/native.lua', out)

    def test_sync_keeps_adapted_warning_until_reviewed(self):
        self.synced()
        self.put(self.sbo, 'mod/StellarBladeOnline/Scripts/main/boot.lua', b'-- boot 2\n')
        code, out = self.run_tool()
        self.assertEqual(code, 0, out)
        self.assertIn('SBO changed mod/StellarBladeOnline/Scripts/main/boot.lua: review '
                      'mod/StellarCloset/Scripts/host/native.lua', out)
        code, out = self.check()
        self.assertEqual(code, 1)
        self.assertIn('SBO changed mod/StellarBladeOnline/Scripts/main/boot.lua: review '
                      'mod/StellarCloset/Scripts/host/native.lua', out)
        code, out = self.run_tool('--reviewed', 'mod/StellarCloset/Scripts/host/native.lua')
        self.assertEqual(code, 0, out)
        self.assertNotIn('review', out)
        self.assertEqual(self.check()[0], 0)

    def test_reviewing_one_own_file_leaves_the_other(self):
        self.synced()
        self.put(self.sbo, 'native/src/glue/steam.cpp', b'// steam 2\n')
        code, out = self.run_tool('--reviewed', 'native/src/glue/closet.cpp')
        self.assertEqual(code, 0, out)
        self.assertNotIn('review native/src/glue/closet.cpp', out)
        self.assertIn('SBO changed native/src/glue/steam.cpp: review native/src/glue/shared.inc', out)
        code, out = self.check()
        self.assertEqual(code, 1)
        self.assertNotIn('review native/src/glue/closet.cpp', out)
        self.assertIn('SBO changed native/src/glue/steam.cpp: review native/src/glue/shared.inc', out)

    def test_reviewed_must_name_an_adapted_own_file(self):
        self.synced()
        code, out = self.run_tool('--reviewed', 'native/src/closet/keys.h')
        self.assertEqual(code, 2)
        self.assertIn('--reviewed native/src/closet/keys.h is not an adapted own file', out)
        code, out = self.run_tool('--check', '--reviewed', 'native/src/glue/closet.cpp')
        self.assertEqual(code, 2)

    def test_own_file_never_written(self):
        self.put(self.repo, 'native/src/closet/keys.h', b'// own\n')
        code, out = self.run_tool()
        self.assertEqual(code, 2)
        self.assertIn('native/src/closet/keys.h exists and is not a synced file', out)
        self.assertEqual(self.get('native/src/closet/keys.h'), b'// own\n')

    def test_checkout_before_the_rename_stops(self):
        os.rename(os.path.join(self.sbo, 'mod/StellarBladeOnline'), os.path.join(self.sbo, 'mod/StellarCoop'))
        code, out = self.run_tool()
        self.assertEqual(code, 2)
        self.assertIn('it has mod/StellarCoop/Scripts/, from before SBO renamed it', out)
        self.assertEqual(self.check()[0], 2)

    def test_record_from_before_the_rename(self):
        self.synced()
        self.put(self.sbo, 'mod/StellarBladeOnline/Scripts/main/boot.lua', b'-- boot 2\n')
        self.run_tool()  # boot.lua's old SHA kept: native.lua not reviewed.
        path = os.path.join(self.repo, S.RECORD)
        with open(path, encoding='utf-8') as f:
            text = f.read()
        with open(path, 'w', encoding='utf-8') as f:
            f.write(text.replace(S.SCRIPTS_SBO, S.SCRIPTS_SBO_OLD))
        code, out = self.check()
        self.assertEqual(code, 1)
        self.assertEqual(out.splitlines()[:-1], ['SBO changed mod/StellarBladeOnline/Scripts/main/boot.lua: review '
                                                 'mod/StellarCloset/Scripts/host/native.lua'])

    def test_same_bytes_already_here_are_taken(self):
        self.put(self.repo, 'LICENSE', FAKE['LICENSE'])
        self.synced()
        self.assertEqual(self.check()[0], 0)


if __name__ == '__main__':
    unittest.main()
