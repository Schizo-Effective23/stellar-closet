"""Builds Stellar Closet's two release zips into dist/ from a clean commit.

Usage: python -I tools/package.py [--dll PATH]
Without --dll it first builds build/windows/StellarCloset.dll with tools/build.bat (Windows). It refuses a tree with
changes or untracked files: the zips hold the committed files only.

- StellarCloset-<version>-vortex.zip: only SB/Binaries/Win64/ue4ss/Mods/StellarCloset/ (enabled.txt, LICENSE, NOTICE,
  EXCLUDED-PARTIES.md, StellarCloset.dll, Scripts/). Nothing at the zip root, so Vortex puts nothing in the game folder.
- StellarCloset-<version>.zip: the same tree, then README.txt, INSTALL.md, LICENSE, NOTICE, EXCLUDED-PARTIES.md,
  CHANGELOG.md and SHA256SUMS.txt at the root, and source/: the DLL's Corresponding Source (LICENSE sec. 6),
  source/native/ and source/tools/build.bat.

<version> is git describe --tags --always without a leading v, as tools/build.bat bakes into the DLL. Every entry gets
the commit's time and one mode, in sorted order, so one commit and one DLL give the same bytes.
"""
import argparse
import hashlib
import re
import subprocess
import sys
import time
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MOD = 'mod/StellarCloset/'
ZIP_DIR = 'SB/Binaries/Win64/ue4ss/Mods/StellarCloset/'
DLL = 'build/windows/StellarCloset.dll'
MOD_TOP = {'enabled.txt', 'LICENSE', 'NOTICE', 'EXCLUDED-PARTIES.md'}  # Besides Scripts/ and the DLL.
ROOT_DOCS = {'README.txt': 'README.md', 'INSTALL.md': 'docs/INSTALL.md', 'LICENSE': 'LICENSE', 'NOTICE': 'NOTICE',
             'EXCLUDED-PARTIES.md': 'EXCLUDED-PARTIES.md', 'CHANGELOG.md': 'CHANGELOG.md'}
SOURCE = ('native/', 'tools/build.bat')  # Go under source/ in the manual zip.
# The player's own files and the caches the mod makes in game: never shipped, even when committed by mistake.
USER = re.compile(r'(^|/)(closet-thumbs/|closet-index\.txt$|closet-import\.txt$|closet-renamed\.txt$|'
                  r'closet-stock\.txt$|stamp\.txt$|(coop|sbo)-closet[^/]*\.txt$|'
                  r'(coop|sbo)-cns-pack[^/]*$|[^/]*\.log$)')


def git(*args):
    return subprocess.run(['git', *args], cwd=ROOT, capture_output=True, text=True, check=True).stdout


def tracked(prefix):
    return [p for p in git('ls-files', '-z', '--', prefix).split('\0') if p]


def mod_files():
    """The mod folder's committed files that ship, by their path under the mod folder."""
    out = {}
    for path in tracked(MOD):
        rel = path[len(MOD):]
        if (rel in MOD_TOP or rel.startswith('Scripts/')) and not USER.search(rel):
            out[rel] = (ROOT / path).read_bytes()
    return out


def write_zip(path, files, when):
    with zipfile.ZipFile(path, 'w') as archive:
        for name, data in sorted(files.items()):
            entry = zipfile.ZipInfo(name, time.gmtime(when)[:6])
            entry.compress_type, entry.external_attr, entry.create_system = zipfile.ZIP_DEFLATED, 0o100644 << 16, 3
            archive.writestr(entry, data)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--dll', type=Path, help=f'Ship this DLL instead of building {DLL}')
    args = parser.parse_args(argv)
    if git('status', '--porcelain'):
        print('package: the tree has changes or untracked files: commit or remove them first', file=sys.stderr)
        return 1
    dll = args.dll
    if dll is None:
        if subprocess.run(['cmd.exe', '/c', r'tools\build.bat'], cwd=ROOT).returncode:
            print('package: tools/build.bat failed', file=sys.stderr)
            return 1
        dll = ROOT / DLL
    version = git('describe', '--tags', '--always').strip().removeprefix('v')
    when = int(git('log', '-1', '--format=%ct'))
    mod = {ZIP_DIR + rel: data for rel, data in mod_files().items()}
    mod[ZIP_DIR + 'StellarCloset.dll'] = dll.read_bytes()
    manual = {**mod, **{name: (ROOT / src).read_bytes() for name, src in ROOT_DOCS.items()}}
    for prefix in SOURCE:
        manual.update({'source/' + p: (ROOT / p).read_bytes() for p in tracked(prefix)})
    manual['SHA256SUMS.txt'] = ''.join(f'{hashlib.sha256(data).hexdigest()}  {name}\n'
                                       for name, data in sorted(manual.items())).encode()
    out = ROOT / 'dist'
    out.mkdir(exist_ok=True)
    for name, files in ((f'StellarCloset-{version}-vortex.zip', mod), (f'StellarCloset-{version}.zip', manual)):
        write_zip(out / name, files, when)
        print(f'package: dist/{name} ({len(files)} files)')
    return 0


if __name__ == '__main__':
    sys.exit(main())
