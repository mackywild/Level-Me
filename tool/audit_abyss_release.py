"""Audit the *held* Abyss release configuration, not Android signing or QA."""
import argparse
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
IDS = {f"G{i}" for i in range(1, 8)}

def audit(root):
    ledger = json.loads((root / "docs/abyss_release_gate_status.json").read_text())
    if ledger.get("version") != 1 or ledger.get("releaseApproved") is not False:
        raise ValueError("Release approval is not supported by the hold-only audit")
    rows = ledger["gates"]
    if len(rows) != 7 or {row["id"] for row in rows} != IDS:
        raise ValueError("Missing or duplicate gate")
    for row in rows:
        if row["status"] != "open" or not row["remaining"] or not isinstance(row["evidence"], list):
            raise ValueError("Hold ledger must explicitly retain every open gate")
    master = json.loads((root / "assets/master/abyss_master.json").read_text())
    for flag in ("enabled", "recoveryEnabled", "buffEnabled", "purificationEnabled", "skillEnabled"):
        if master.get(flag, False) is not False:
            raise ValueError(f"Unapproved release flag: {flag}")
    if master.get("enabled") is not False:
        raise ValueError("Missing explicit master hold")
    for filename in ("abyss_approved_economy.dart", "abyss_approved_skill_catalog.dart"):
        source = (root / "lib/world" / filename).read_text()
        if not re.search(r"static\s+const\s+productionEnabled\s*=\s*false\s*;", source):
            raise ValueError(f"Missing explicit production hold: {filename}")
    world = json.loads((root / "assets/master/world_encounters.json").read_text())
    if {e["stage"] for e in world["encounters"]} != {1, 2, 3} or len(world["encounters"]) != 12:
        raise ValueError("Unapproved stage publication")
    if "test/fixtures" in (root / "pubspec.yaml").read_text():
        raise ValueError("Trial fixture mentioned in app manifest")
    return rows

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--require-ready", action="store_true", help="Fail while release gates are open")
    args = parser.parse_args()
    try:
        rows = audit(ROOT)
    except (ValueError, KeyError, TypeError, OSError) as error:
        print(f"FAIL: {error}", file=sys.stderr)
        return 1
    for row in rows:
        print(f'{row["id"]}: OPEN — {row["remaining"]}')
    print("HOLD: production disabled; this is not a release certification.")
    return 1 if args.require_ready else 0

if __name__ == "__main__":
    sys.exit(main())
