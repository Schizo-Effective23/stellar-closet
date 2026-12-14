"""tools/package.py on a clone of this repository with the working tree's files, a fake DLL and the player's files
committed by mistake. Run: python -I tests/tools/package_test.py"""
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ZIP_DIR = 'SB/Binaries/Win64/ue4ss/Mods/StellarCloset/'
DLL = b'MZ fake StellarCloset.dll'
# Files the mod and the player make in the mod folder: never in a zip.
USER = ['coop-closet.txt', 'coop-closet-lily-colour.txt', 'closet-index.txt', 'closet-import.txt', 'stamp.txt',
        'closet-native.log', 'coop-cns-packs.txt', 'coop-cns-pack-0.json', 'closet-thumbs/fit/a.png',
        'Scripts/closet-thumbs/fit/b.png', 'sbo-closet.txt', 'sbo-closet-weapon.txt', 'sbo-cns-packs.txt',
        'sbo-cns-pack-0.json', 'closet-renamed.txt', 'closet-stock.txt']


def git(cwd, *args):
    return subprocess.run(['git', '-c', 'user.name=t', '-c', 'user.email=t@t', *args], cwd=cwd, check=True,
                          capture_output=True, text=True).stdout


class PackageTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp()
        cls.repo = os.path.join(cls.tmp, 'repo')
        git(ROOT, 'clone', '-q', ROOT, cls.repo)
        # The working tree as it is, so the files under test need no commit first.
        for rel in git(ROOT, 'ls-files', '--cached', '--others', '--exclude-standard').splitlines():
            src, dst = os.path.join(ROOT, rel), os.path.join(cls.repo, rel)
            if os.path.exists(src):
                os.makedirs(os.path.dirname(dst), exist_ok=True)
                shutil.copyfile(src, dst)
            elif os.path.exists(dst):
                os.remove(dst)
        for rel in USER:
            path = os.path.join(cls.repo, 'mod', 'StellarCloset', rel)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, 'w') as f:
                f.write('player file\n')
        git(cls.repo, 'add', '-f', '.')
        git(cls.repo, 'commit', '-q', '-m', 'test: user files')
        cls.dll = os.path.join(cls.tmp, 'StellarCloset.dll')
        with open(cls.dll, 'wb') as f:
            f.write(DLL)
        cls.vortex, cls.manual = cls.package()

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    @classmethod
    def package(cls):
        run = subprocess.run([sys.executable, '-I', 'tools/package.py', '--dll', cls.dll], cwd=cls.repo,
                             capture_output=True, text=True)
        assert run.returncode == 0, run.stderr
        ver = git(cls.repo, 'describe', '--tags', '--always').strip().removeprefix('v')
        dist = os.path.join(cls.repo, 'dist')
        return (os.path.join(dist, f'StellarCloset-{ver}-vortex.zip'), os.path.join(dist, f'StellarCloset-{ver}.zip'))

    def entries(self, path):
        with zipfile.ZipFile(path) as z:
            return {name: z.read(name) for name in z.namelist()}

    def tracked(self, prefix):
        return [p for p in git(self.repo, 'ls-files', prefix).splitlines()]

    def test_vortex_zip_holds_only_the_mod_folder(self):
        files = self.entries(self.vortex)
        want = {ZIP_DIR + p[len('mod/StellarCloset/'):] for p in self.tracked('mod/StellarCloset/Scripts')}
        want |= {ZIP_DIR + n for n in ('enabled.txt', 'LICENSE', 'NOTICE', 'EXCLUDED-PARTIES.md', 'StellarCloset.dll')}
        want -= {ZIP_DIR + 'Scripts/closet-thumbs/fit/b.png'}
        self.assertEqual(set(files), want)
        self.assertIn(ZIP_DIR + 'Scripts/main.lua', files)
        self.assertEqual(files[ZIP_DIR + 'StellarCloset.dll'], DLL)

    def test_manual_zip_adds_the_root_docs_and_the_source(self):
        files, mod = self.entries(self.manual), set(self.entries(self.vortex))
        source = {'source/' + p for p in self.tracked('native') + ['tools/build.bat']}
        root = {'README.txt', 'INSTALL.md', 'LICENSE', 'NOTICE', 'EXCLUDED-PARTIES.md', 'CHANGELOG.md',
                'SHA256SUMS.txt'}
        self.assertEqual(set(files), mod | root | source)
        for name in ('source/native/CMakeLists.txt', 'source/native/clang-cl.cmake',
                     'source/native/src/glue/closet.cpp', 'source/tools/build.bat'):
            self.assertIn(name, files)
        with open(os.path.join(self.repo, 'README.md'), 'rb') as f:
            self.assertEqual(files['README.txt'], f.read())

    def test_no_user_file_no_test_file(self):
        for path in (self.vortex, self.manual):
            for name in self.entries(path):
                self.assertFalse(any(name.endswith(u) for u in USER), name)
                self.assertNotIn('closet-thumbs', name)
                self.assertFalse(name.startswith('tests/') or 'tests/lua/support' in name, name)

    def test_sha256sums_match_the_unzipped_files(self):
        out = os.path.join(self.tmp, 'unzipped')
        with zipfile.ZipFile(self.manual) as z:
            z.extractall(out)
        with open(os.path.join(out, 'SHA256SUMS.txt'), encoding='utf-8') as f:
            sums = dict(reversed(line.split('  ', 1)) for line in f.read().splitlines())
        on_disk = {os.path.relpath(os.path.join(top, n), out).replace(os.sep, '/')
                   for top, _, names in os.walk(out) for n in names}
        self.assertEqual(set(sums), on_disk - {'SHA256SUMS.txt'})
        for name, digest in sums.items():
            with open(os.path.join(out, name), 'rb') as f:
                self.assertEqual(hashlib.sha256(f.read()).hexdigest(), digest, name)

    def test_same_commit_same_bytes(self):
        with open(self.vortex, 'rb') as a, open(self.manual, 'rb') as b:
            before = a.read(), b.read()
        vortex, manual = self.package()
        with open(vortex, 'rb') as a, open(manual, 'rb') as b:
            self.assertEqual((a.read(), b.read()), before)

    def test_dirty_tree_refused(self):
        stray = os.path.join(self.repo, 'stray.txt')
        with open(stray, 'w') as f:
            f.write('x\n')
        try:
            run = subprocess.run([sys.executable, '-I', 'tools/package.py', '--dll', self.dll], cwd=self.repo,
                                 capture_output=True, text=True)
        finally:
            os.remove(stray)
        self.assertEqual(run.returncode, 1)
        self.assertIn('untracked', run.stderr)

    def test_licence_files_in_both_zips(self):
        with open(os.path.join(ROOT, 'tools', 'sbo_sync.json'), encoding='utf-8') as f:
            sbo = json.load(f)['files']
        vortex, manual = self.entries(self.vortex), self.entries(self.manual)
        for name in ('LICENSE', 'NOTICE', 'EXCLUDED-PARTIES.md'):
            self.assertEqual(vortex[ZIP_DIR + name], manual[name], name)
            self.assertEqual(manual[ZIP_DIR + name], manual[name], name)
        for name in ('LICENSE', 'EXCLUDED-PARTIES.md'):  # Byte for byte SBO's (LICENSE sec. 18, Appendix A).
            self.assertEqual(hashlib.sha256(manual[name]).hexdigest(), sbo[name]['sbo'], name)
        self.assertIn(b'\nSTELLAR CLOSET\n', manual['NOTICE'])
        self.assertIn(b'source/', manual['NOTICE'])
        self.assertTrue(any(n.startswith('source/native/src/') for n in manual))


if __name__ == '__main__':
    unittest.main()
