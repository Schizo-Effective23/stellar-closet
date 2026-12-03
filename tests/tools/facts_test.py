"""Every game address in native/src, in code or in a comment, has a fact in tools/ghidra_facts.json, so the
Ghidra re-read (ghidra_call.py --check) covers it. Run: python -I tests/tools/facts_test.py"""
import json
import os
import re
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


if __name__ == '__main__':
    unittest.main()
