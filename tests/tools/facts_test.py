"""Every game address in native/src, in code or in a comment, has a fact in tools/ghidra_facts.json, so the
Ghidra re-read (ghidra_call.py --check) covers it. Each fact's bytes point where its name says. Each [reg+offset]
its name gives is in its bytes and in native/src. Run: python -I tests/tools/facts_test.py"""
import json
import os
import re
import struct
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
# An address in the game image (base 0x140000000), as the code writes it.
ADDRESS = re.compile(r'0x1[45][0-9a-f]{7}\b')


def native_addresses():
    found = {}
    for top, _, files in os.walk(os.path.join(ROOT, 'native', 'src')):
        for name in files:
            path = os.path.join(top, name)
            with open(path, encoding='utf-8') as f:
                for a in ADDRESS.findall(f.read().lower()):
                    found.setdefault(a, os.path.relpath(path, ROOT))
    return found


def load_facts():
    with open(os.path.join(ROOT, 'tools', 'ghidra_facts.json'), encoding='utf-8') as f:
        return json.load(f)


def native_text():
    text = ''
    for top, _, files in os.walk(os.path.join(ROOT, 'native', 'src')):
        for name in files:
            with open(os.path.join(top, name), encoding='utf-8') as f:
                text += f.read().lower()
    return text


def targets(address, data):
    """The image addresses a fact's bytes point at: an 8-byte pointer, or the rip-relative target of a CALL or JMP
    (E8/E9 rel32) or of a REX.W instruction with a [rip+disp32] operand ending the bytes."""
    out = []
    if len(data) == 8:
        out.append(struct.unpack('<Q', data)[0])
    end = address + len(data)
    if len(data) == 5 and data[0] in (0xe8, 0xe9):
        out.append(end + struct.unpack('<i', data[1:])[0])
    if len(data) >= 7 and data[-7] in (0x48, 0x4c) and (data[-5] & 0xc7) == 0x05:
        out.append(end + struct.unpack('<i', data[-4:])[0])
    return [t for t in out if 0x140000000 <= t < 0x150000000]


class FactsTest(unittest.TestCase):
    def test_every_native_address_has_a_fact(self):
        with open(os.path.join(ROOT, 'tools', 'ghidra_facts.json'), encoding='utf-8') as f:
            facts = json.load(f)
        # A fact names an address as 0x... or as FUN_/DAT_ followed by its digits.
        named = ' '.join((x['name'] + ' ' + x['address']).lower() for x in facts)
        missing = sorted(f'{a} ({where})' for a, where in native_addresses().items() if a[2:] not in named)
        self.assertEqual(missing, [])

    def test_facts_are_read_bytes(self):
        with open(os.path.join(ROOT, 'tools', 'ghidra_facts.json'), encoding='utf-8') as f:
            facts = json.load(f)
        for x in facts:
            self.assertRegex(x['address'], r'^0x1[45][0-9a-f]{7}$', x['name'])
            self.assertRegex(x['hex'], r'^([0-9a-f]{2})+$', x['name'])

    def test_decoded_targets_are_named(self):
        # What Ghidra's bytes point at is what the fact's name says they point at (0x..., FUN_, DAT_ or LAB_).
        wrong = []
        for x in load_facts():
            name = x['name'].lower()
            named = {int(a, 16) for a in re.findall(r'(?:0x|fun_|dat_|lab_)(1[45][0-9a-f]{7})\b', name)}
            for t in targets(int(x['address'], 16), bytes.fromhex(x['hex'])):
                if t not in named:
                    wrong.append(f"{x['address']} points at 0x{t:x}: {x['name']}")
        self.assertEqual(wrong, [])

    def test_named_offsets_are_in_the_bytes_and_the_code(self):
        # An operand [reg+0x..] in a fact's name is in Ghidra's bytes (disp8 or disp32) and is a value native/src uses.
        code = native_text()
        used = {int(v, 16) for v in re.findall(r'0x[0-9a-f]+', code)} | {int(v) for v in re.findall(r'\b\d+\b', code)}
        wrong = []
        for x in load_facts():
            data = bytes.fromhex(x['hex'])
            for v in (int(m, 16) for m in re.findall(r'\[[a-z0-9]+\+(0x[0-9a-f]+)\]', x['name'].lower())):
                if struct.pack('<i', v) not in data and not (v < 0x80 and bytes([v]) in data):
                    wrong.append(f"{x['address']} +0x{v:x} not in its bytes: {x['name']}")
                if v not in used:
                    wrong.append(f"{x['address']} +0x{v:x} not in native/src: {x['name']}")
        self.assertEqual(wrong, [])


if __name__ == '__main__':
    unittest.main()
