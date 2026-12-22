"""Verify the packaged APK, including the exact ST01 pack and Flutter ABIs."""
from pathlib import Path
from zipfile import ZipFile

with ZipFile("build/app/outputs/flutter-apk/app-release.apk") as apk:
    pack = Path("android/app/src/main/assets/st01.pck").read_bytes()
    if not pack.startswith(b"GDPC") or apk.read("assets/st01.pck") != pack:
        raise SystemExit("Missing or mismatched ST01 pack")
    abis = {p.split("/")[1] for p in apk.namelist()
            if p.startswith("lib/") and p.endswith("/libflutter.so")}
    if not abis:
        raise SystemExit("No Flutter native libraries")
    for abi in sorted(abis):
        for library in ("libgodot_android.so", "libc++_shared.so"):
            if apk.getinfo(f"lib/{abi}/{library}").file_size == 0:
                raise SystemExit(f"Empty {abi}/{library}")
    manifest = apk.read("AndroidManifest.xml")
    for name in ("LevelActivity", "BattleActivity", ":st01"):
        if name.encode() not in manifest and name.encode("utf-16le") not in manifest:
            raise SystemExit(f"Missing Android host entry {name}")
    print("Verified ST01 pack, activities and libraries for", sorted(abis))
