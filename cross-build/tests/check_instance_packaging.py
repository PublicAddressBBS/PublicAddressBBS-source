"""Check shared-code packaging and protection against archived helper segments."""
from pathlib import Path
import json
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'mpw'))
import instances
import site_resources
from resources import Resource, write_fork, macbinary


class InstancePackaging(unittest.TestCase):
    def test_archived_long_keyword_is_preserved(self):
        source = Path(__file__).resolve().parents[2] / 'modules/resources/TextFile.rsrc'
        from resources import read_fork
        info = read_fork(source.read_bytes())[b'XINF', 0].data
        before = bytes(info)
        instances.validate_info(info)
        self.assertEqual(info[24:37], b'\x0cHIERSHOWTEXT')
        self.assertEqual(info, before)

    def test_metadata_string_cannot_extend_beyond_resource(self):
        for size, length in ((35, 0), (36, 12), (49, 255)):
            info = bytearray(size)
            info[24] = length
            with self.assertRaises(ValueError):
                instances.validate_info(info)

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.resources = self.root / 'modules/resources'
        self.resources.mkdir(parents=True)
        sources = self.root / 'modules/ported'
        sources.mkdir()
        (sources / 'Example.p').write_text('{PA host: v1.0b4d6}\n', encoding='utf8')
        self.manifest = self.resources / 'instances.json'
        self.manifest.write_text(json.dumps({'Example': {
            'host': 'v1.0b4d6', 'instances': [
                {'name': 'Second Instance', 'resources': 'second.rsrc'}]}}), encoding='utf8')
        info = bytearray(36)
        info[24:28] = b'\x03TWO'
        self.second = {
            (b'XINF', 0): Resource(b'XINF', 0, bytes(info), b'Metadata', 4),
            (b'STR ', 1): Resource(b'STR ', 1, b'\x03two', b'Instance setting', 8),
        }
        (self.resources / 'second.rsrc').write_bytes(write_fork(self.second))
        self.code = Resource(b'XTRN', 42, b'\x4e\x75', b'Compiled Pascal', 0)
        self.first = {(b'XTRN', 42): self.code,
                      (b'XINF', 0): Resource(b'XINF', 0, bytes(36)),
                      (b'STR ', 1): Resource(b'STR ', 1, b'\x03one')}
        self.out = self.root / 'out'
        self.out.mkdir()
        self.patches = [patch.object(instances, 'ROOT', self.root),
                        patch.object(instances, 'MANIFEST', self.manifest)]
        for item in self.patches:
            item.start()

    def tearDown(self):
        for item in reversed(self.patches):
            item.stop()
        self.temp.cleanup()

    def test_one_code_two_distinct_configuration_sets(self):
        instances.package_instances('Example', 'First Instance', self.out, self.first)
        first_name, first = site_resources.unpack_module(self.out / 'Example.bin')
        second_name, second = site_resources.unpack_module(self.out / 'Example.instance-1.bin')
        self.assertEqual((first_name, second_name), ('First Instance', 'Second Instance'))
        self.assertEqual(first, self.first)
        self.assertEqual(second.pop((b'XTRN', 42)), self.code)
        self.assertEqual(second, self.second)

    def test_dev_build_does_not_package_prod_aliases(self):
        (self.root / 'modules/ported/Example.p').write_text('unit Example;\n', encoding='utf8')
        instances.package_instances('Example', 'First Instance', self.out, self.first)
        self.assertTrue((self.out / 'Example.bin').exists())
        self.assertFalse((self.out / 'Example.instance-1.bin').exists())

    def test_original_helper_resource_is_rejected(self):
        contaminated = dict(self.second)
        contaminated[b'XTRN', 2] = Resource(b'XTRN', 2, b'old runtime')
        (self.resources / 'second.rsrc').write_bytes(write_fork(contaminated))
        with self.assertRaisesRegex(ValueError, 'executable XTRN'):
            instances.package_instances('Example', 'First Instance', self.out, self.first)

    def test_capture_skips_old_helper_and_apply_rejects_it(self):
        baseline, live, override = [self.out / name for name in ('base.bin', 'live.bin', 'site.json')]
        baseline.write_bytes(macbinary('First Instance', self.first))
        changed = dict(self.first)
        changed[b'XTRN', 42] = Resource(b'XTRN', 42, b'original main')
        changed[b'XTRN', 2] = Resource(b'XTRN', 2, b'original runtime')
        changed[b'STR ', 1] = Resource(b'STR ', 1, b'\x04site')
        live.write_bytes(macbinary('First Instance', changed))
        site_resources.capture(baseline, live, override)
        saved = json.loads(override.read_text('utf8'))
        self.assertEqual(len(saved['resources']), 1)
        site_resources.apply(baseline, override, self.out / 'applied.bin')
        _, applied = site_resources.unpack_module(self.out / 'applied.bin')
        self.assertEqual(applied[b'XTRN', 42], self.code)
        self.assertNotIn((b'XTRN', 2), applied)
        self.assertEqual(applied[b'STR ', 1], changed[b'STR ', 1])
        saved['resources'].append({'type': b'XTRN'.hex(), 'id': 2})
        override.write_text(json.dumps(saved), encoding='utf8')
        with self.assertRaisesRegex(ValueError, 'override module code'):
            site_resources.apply(baseline, override, self.out / 'invalid.bin')

    def test_leading_space_identity_and_name_limits(self):
        instances.validate_name(' Module Prefs')
        for name in (' ', '  Module Prefs', 'A' * 32, '../outside', 'Folder:Module'):
            with self.assertRaises(ValueError):
                instances.validate_name(name)

    def test_resource_path_cannot_escape_resource_directory(self):
        self.manifest.write_text(json.dumps({'Example': {'host': 'v1.0b4d6', 'instances': [
            {'name': 'Other', 'resources': '../ported/Example.p'}]}}), encoding='utf8')
        with self.assertRaisesRegex(ValueError, 'Invalid instance resource template'):
            instances.specifications('Example', 'First Instance', self.out)


if __name__ == '__main__':
    unittest.main()
