"""Copy Stellar Blade Online's closet and the shared pieces it needs into Stellar Closet.

One way, SBO to here:
    python tools/sync_from_sbo.py --sbo <SBO checkout>           writes the copies and tools/sbo_sync.json
    python tools/sync_from_sbo.py --sbo <SBO checkout> --check   changes nothing, exits 1 on any drift
    python tools/sync_from_sbo.py --sbo <SBO checkout> --reviewed <own file>   after you brought that own file in
        step with its changed SBO sources: records their new SHA-256. Without it the sync keeps the old one,
        so --check goes on naming the own file.

Every synced text file gets a first line saying whose copy it is, then the rewrites (REWRITES). LICENSE and
EXCLUDED-PARTIES.md are copied byte for byte. PNGs and the compat .closet.json sidecars are copied as they are.
Own files are never written.
"""
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys

SCRIPTS_SBO = 'mod/StellarBladeOnline/Scripts/'
# SBO's folder before its rename (da9d46fa2, 6 Dec 2026): a checkout with it is refused, and a record's paths in it
# are read as SCRIPTS_SBO's.
SCRIPTS_SBO_OLD = 'mod/StellarCoop/Scripts/'
SCRIPTS_HERE = 'mod/StellarCloset/Scripts/'
# SBO keeps the closet's icons in Git LFS here (StellarBladeOnline/stellar-blade-online#62); its install ships them in
# Scripts/closet/ui/icons/. An older SBO has them in SCRIPTS_SBO itself: both are read.
ICONS_SBO = 'assets/sbo/SB/Binaries/Win64/ue4ss/Mods/StellarBladeOnline/Scripts/closet/ui/icons/'
LFS_POINTER = b'version https://git-lfs.github.com/spec/v1\n'  # How a file not pulled from Git LFS starts.
RECORD = 'tools/sbo_sync.json'

# Modules the host requires besides the closet's own (section 3 of the plan).
HOST_ROOTS = ['ui.kit.notice', 'core.where', 'core.link', 'ui.text']
# Modules UE4SS gives, not files in SBO's Scripts.
EXTERNAL = {'UEHelpers'}

NATIVE_FILES = [
    'native/src/ui/pad.h', 'native/src/ui/pad_game.inc', 'native/src/ui/pad_worker.inc',
    'native/src/ui/pause_tab.h', 'native/src/ui/pause_tab_game.inc',
    'native/src/link/pak_list.h', 'native/src/game/memory.h',
    'tests/native/ui/pad_test.cpp', 'tests/native/ui/pause_tab_test.cpp',
    'docs/closet/closet.md', 'docs/closet/cns-import.md',
]
NATIVE_DIRS = ['native/src/closet/', 'tests/native/closet/']
# Byte for byte, no header, no rewrite: LICENSE sec. 18 and Appendix A ship unchanged.
VERBATIM = {'LICENSE': ['LICENSE', 'mod/StellarCloset/LICENSE'],
            'EXCLUDED-PARTIES.md': ['EXCLUDED-PARTIES.md', 'mod/StellarCloset/EXCLUDED-PARTIES.md']}
# Left out: it tests SBO's module loader, which Stellar Closet does not have.
SKIP_TESTS = {'tests/lua/closet/off_test.lua'}

# Own files adapted from SBO shared pieces: never written here, --check names them when their SBO source changes.
ADAPTED = {
    'mod/StellarCloset/Scripts/main.lua': ['mod/StellarBladeOnline/Scripts/main.lua'],
    'mod/StellarCloset/Scripts/host/host.lua': [
        'mod/StellarBladeOnline/Scripts/main/frame.lua', 'mod/StellarBladeOnline/Scripts/main/base.lua',
        'mod/StellarBladeOnline/Scripts/main/commands.lua', 'mod/StellarBladeOnline/Scripts/main/pass.lua'],
    'mod/StellarCloset/Scripts/host/native.lua': ['mod/StellarBladeOnline/Scripts/main/boot.lua'],
    'mod/StellarCloset/Scripts/host/input.lua': [
        'mod/StellarBladeOnline/Scripts/main/keys.lua', 'mod/StellarBladeOnline/Scripts/main/input.lua'],
    'mod/StellarCloset/Scripts/host/kit.lua': ['mod/StellarBladeOnline/Scripts/ui/kit/kit.lua'],
    'mod/StellarCloset/Scripts/host/pause_master.lua': ['mod/StellarBladeOnline/Scripts/ui/kit/pause_tab.lua'],
    'native/src/game/pilot.h': ['native/src/game/pilot.h'],
    'native/src/glue/closet.cpp': [
        'native/src/glue/tick.cpp', 'native/src/glue/steam.cpp', 'native/src/glue/tick/worker.inc',
        'native/src/game/partner/engine.h'],
    'native/src/glue/shared.inc': [
        'native/src/glue/tick/pose_game_shared.inc', 'native/src/glue/tick/fight_worker_shared.inc',
        'native/src/glue/tick/world_worker_shared.inc', 'native/src/glue/tick/freeze_game_shared.inc',
        'native/src/glue/tick/fight_game_shared.inc', 'native/src/glue/tick/debug_game_shared.inc',
        'native/src/game/dev_panels.h', 'native/src/glue/tick/worker.inc', 'native/src/glue/steam.cpp',
        'native/src/online/saves/watch.h', 'native/src/ui/pad_game.inc'],
}

REWRITES = [
    (ICONS_SBO, SCRIPTS_HERE + 'closet/ui/icons/'),  # Where plan() puts the icons: slots_test.lua reads them.
    ('StellarBladeOnline.dll', 'StellarCloset.dll'),
    ('[SBO][CL]', '[StellarCloset]'),
    ('mod/StellarBladeOnline/Scripts/', 'mod/StellarCloset/Scripts/'),
    ('coop closet', 'closet'),
    ('sbo closet', 'closet'),  # SBO's console word since its rename; ours is closet.
]

# require('a.b'), require "a.b", pcall(require,'a.b'). A name ends in a word, so require('ui.text.'..x) is skipped.
NAME = r"[A-Za-z_][\w-]*(?:\.[A-Za-z_][\w-]*)*"
REQUIRE = re.compile(r"""(?:\brequire\s*\(?\s*|\bpcall\s*\(\s*require\s*,\s*)(['"])(""" + NAME + r""")\1""")


class SyncError(Exception):
    pass


def sha(data):
    return hashlib.sha256(data).hexdigest()


def read(root, rel):
    with open(os.path.join(root, rel), 'rb') as f:
        return f.read()


def walk(root, rel_dir):
    out = []
    base = os.path.join(root, rel_dir)
    for d, _, files in os.walk(base):
        for name in files:
            out.append(os.path.relpath(os.path.join(d, name), root).replace(os.sep, '/'))
    return sorted(out)


def module_file(name):
    return SCRIPTS_SBO + name.replace('.', '/') + '.lua'


def requires(data):
    return [m.group(2) for m in REQUIRE.finditer(data.decode('utf-8'))]


def closure(sbo, start_files, start_names, known):
    """Module files reached from start_files and start_names, minus those in known."""
    seen, todo = set(), list(start_names)
    for rel in start_files:
        todo += requires(read(sbo, rel))
    while todo:
        name = todo.pop()
        if name in EXTERNAL:
            continue
        rel = module_file(name)
        if rel in seen or rel in known:
            continue
        if not os.path.isfile(os.path.join(sbo, rel)):
            raise SyncError(f'required module {name} has no file {rel} in SBO')
        seen.add(rel)
        todo += requires(read(sbo, rel))
    return seen


def plan(sbo):
    """{here path: SBO path} of every synced file."""
    if not os.path.isdir(os.path.join(sbo, SCRIPTS_SBO)):
        old = os.path.isdir(os.path.join(sbo, SCRIPTS_SBO_OLD))
        raise SyncError(f'no {SCRIPTS_SBO} in {sbo}' + (
            f': it has {SCRIPTS_SBO_OLD}, from before SBO renamed it (da9d46fa2); check out dev or later' if old else ''))
    closet = [p for p in walk(sbo, SCRIPTS_SBO + 'closet/') if p.endswith(('.lua', '.png', '.closet.json'))]
    shipped = closure(sbo, [p for p in closet if p.endswith('.lua')], HOST_ROOTS, set(closet))
    tests = [p for p in walk(sbo, 'tests/lua/closet/') if p not in SKIP_TESTS]
    extras = closure(sbo, [p for p in tests if p.endswith('.lua')], [], set(closet) | shipped)
    out = {}
    for src in closet + sorted(shipped):
        out[SCRIPTS_HERE + src[len(SCRIPTS_SBO):]] = src
    for src in walk(sbo, ICONS_SBO):
        if src.endswith('.png'):
            if read(sbo, src).startswith(LFS_POINTER):
                raise SyncError(f'{src} is a Git LFS pointer, not the icon: run git lfs pull in {sbo}')
            out[SCRIPTS_HERE + 'closet/ui/icons/' + src[len(ICONS_SBO):]] = src
    for src in tests:
        out[src] = src
    for src in sorted(extras):
        out['tests/lua/support/' + src[len(SCRIPTS_SBO):]] = src
    for d in NATIVE_DIRS:
        for src in walk(sbo, d):
            out[src] = src
    for src in NATIVE_FILES:
        if not os.path.isfile(os.path.join(sbo, src)):
            raise SyncError(f'{src} is gone from SBO')
        out[src] = src
    for src, dests in VERBATIM.items():
        for dest in dests:
            out[dest] = src
    for dest in out:
        if dest in ADAPTED:
            raise SyncError(f'{dest} is an own file: the sync never writes it')
    return out


def header(src, commit):
    text = (f"Stellar Closet's copy of Stellar Blade Online's {src} (MotherSphere, SBO License 1.0 or later), "
            f"synced from {commit} by tools/sync_from_sbo.py. Change it in SBO.")
    if src.endswith('.lua'):
        return '-- ' + text
    if src.endswith('.md'):
        return '<!-- ' + text + ' -->'
    if src.endswith(('.h', '.inc', '.cpp', '.c', '.hpp')):
        return '// ' + text
    raise SyncError(f'no comment form for {src}')


def copy_of(src, data, commit):
    if src in VERBATIM or src.endswith(('.png', '.json')):  # JSON has no comment form for the header.
        return data
    text = data.decode('utf-8')
    for old, new in REWRITES:
        text = text.replace(old, new)
    eol = '\r\n' if '\r\n' in text else '\n'
    return (header(src, commit) + eol + text).encode('utf-8')


def sbo_commit(sbo):
    return subprocess.run(['git', '-C', sbo, 'rev-parse', '--short=8', 'HEAD'], check=True, capture_output=True,
                          text=True).stdout.strip()


def load_record(repo):
    path = os.path.join(repo, RECORD)
    if not os.path.isfile(path):
        return {'sbo_commit': None, 'files': {}, 'adapted': {}}
    with open(path, encoding='utf-8') as f:
        record = json.load(f)
    # A record written before SBO's rename names its sources in SCRIPTS_SBO_OLD: read them as SCRIPTS_SBO's.
    new = lambda src: SCRIPTS_SBO + src[len(SCRIPTS_SBO_OLD):] if src.startswith(SCRIPTS_SBO_OLD) else src
    for r in record['files'].values():
        r['src'] = new(r['src'])
    record['adapted'] = {own: {new(src): s for src, s in srcs.items()} for own, srcs in record['adapted'].items()}
    return record


def drift(sbo, repo, files, record):
    """Lines that say how here differs from SBO and from the record; empty when in step."""
    out = []
    rec = record['files']
    for dest, src in files.items():
        r = rec.get(dest)
        if r is None:
            out.append(f'new in SBO: {src} (run the sync)')
            continue
        if sha(read(sbo, src)) != r['sbo']:
            out.append(f'changed in SBO: {src} (run the sync)')
        local = os.path.join(repo, dest)
        if not os.path.isfile(local) or sha(read(repo, dest)) != r['copy']:
            out.append(f'changed here: {dest} (a synced file: undo the edit, change it in SBO)')
    for dest in sorted(set(rec) - set(files)):
        out.append(f'gone from SBO: {rec[dest]["src"]} (run the sync to delete {dest})')
    for own, srcs in sorted(ADAPTED.items()):
        for src in srcs:
            if not os.path.isfile(os.path.join(sbo, src)):
                out.append(f'gone from SBO: {src}: review {own}')
            elif sha(read(sbo, src)) != record['adapted'].get(own, {}).get(src):
                out.append(f'SBO changed {src}: review {own}')
    return out


def adapted_shas(sbo, old, reviewed):
    """({own: {src: sha}}, review lines). A changed source keeps its old SHA until its own file is in reviewed."""
    out, pending = {}, []
    for own, srcs in sorted(ADAPTED.items()):
        mine = {}
        for src in srcs:
            now = sha(read(sbo, src)) if os.path.isfile(os.path.join(sbo, src)) else None
            was = old.get(own, {}).get(src)
            if was is not None and now != was and own not in reviewed:
                mine[src] = was
                pending.append(f'SBO changed {src}: review {own}, then run the sync with --reviewed {own}')
            elif now is not None:
                mine[src] = now
        out[own] = mine
    return out, pending


def sync(sbo, repo, reviewed=()):
    unknown = sorted(set(reviewed) - set(ADAPTED))
    if unknown:
        raise SyncError(f'--reviewed {unknown[0]} is not an adapted own file')
    files = plan(sbo)
    commit = sbo_commit(sbo)
    record = load_record(repo)
    rec = record['files']
    writes = {}
    for dest, src in files.items():
        data = copy_of(src, read(sbo, src), commit)
        local = os.path.join(repo, dest)
        if dest not in rec and os.path.isfile(local) and read(repo, dest) != data:
            raise SyncError(f'{dest} exists and is not a synced file: the sync never writes over an own file')
        writes[dest] = (src, data)
    for dest in sorted(set(rec) - set(files)):
        local = os.path.join(repo, dest)
        if os.path.isfile(local):
            os.remove(local)
    new = {}
    for dest, (src, data) in sorted(writes.items()):
        local = os.path.join(repo, dest)
        os.makedirs(os.path.dirname(local) or '.', exist_ok=True)
        with open(local, 'wb') as f:
            f.write(data)
        new[dest] = {'src': src, 'sbo': sha(read(sbo, src)), 'copy': sha(data)}
    adapted, pending = adapted_shas(sbo, record['adapted'], reviewed)
    out = {'sbo_commit': commit, 'files': new, 'adapted': adapted,
           'png': sorted(d for d in new if d.endswith('.png'))}
    path = os.path.join(repo, RECORD)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(out, f, indent=1, sort_keys=True)
        f.write('\n')
    return len(new), commit, pending


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument('--sbo', required=True, help='SBO checkout (read only)')
    ap.add_argument('--repo', default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                    help='Stellar Closet checkout (default: this one)')
    ap.add_argument('--check', action='store_true', help='change nothing, exit 1 on any drift')
    ap.add_argument('--reviewed', action='append', default=[], metavar='OWN_FILE',
                    help='record the current SBO sources of this adapted own file (repeatable)')
    a = ap.parse_args(argv)
    try:
        if a.check and a.reviewed:
            raise SyncError('--reviewed records a review: run it without --check')
        if a.check:
            lines = drift(a.sbo, a.repo, plan(a.sbo), load_record(a.repo))
            for line in lines:
                print(line)
            print(f'{len(lines)} drift' if lines else 'in step with SBO')
            return 1 if lines else 0
        n, commit, pending = sync(a.sbo, a.repo, a.reviewed)
        for line in pending:
            print(line)
        print(f'synced {n} files from SBO {commit}')
        return 0
    except SyncError as e:
        print(f'STOP: {e}', file=sys.stderr)
        return 2


if __name__ == '__main__':
    sys.exit(main())
