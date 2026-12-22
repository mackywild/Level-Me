import json
from pathlib import Path
import shutil
import tempfile
import unittest
from audit_abyss_release import audit, ROOT

class ReleaseHoldTest(unittest.TestCase):
    def test_repository_hold(self):
        self.assertEqual(len(audit(ROOT)), 7)

    def test_mutations_fail_closed(self):
        paths = ["docs/abyss_release_gate_status.json", "assets/master/abyss_master.json",
                 "assets/master/world_encounters.json", "lib/world/abyss_approved_economy.dart",
                 "lib/world/abyss_approved_skill_catalog.dart", "pubspec.yaml"]
        for target, mutate in [
            (paths[0], lambda v: v.replace('"releaseApproved": false', '"releaseApproved": true')),
            (paths[1], lambda v: v.replace('"enabled": false', '"enabled": true', 1)),
            (paths[3], lambda v: v.replace("productionEnabled=false", "productionEnabled=true")),
            (paths[5], lambda v: v + "\n    - test/fixtures/\n"),
        ]:
            with self.subTest(target=target), tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp)
                for path in paths:
                    dest = root / path
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copyfile(ROOT / path, dest)
                dest = root / target
                dest.write_text(mutate(dest.read_text()))
                with self.assertRaises(ValueError):
                    audit(root)

if __name__ == "__main__":
    unittest.main()
