"""Run from a terminal outside the editor. All paths are project-relative."""
import argparse
from pathlib import Path
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
args = argparse.ArgumentParser()
args.add_argument("--editor", type=Path, help="Path to UnrealEditor or UnrealEditor.exe")
args.add_argument("--blender", default="blender")
args.add_argument("--godot", default="godot", help="Godot 4.5.1 console executable")
args.add_argument("--preview", action="store_true", help="Validate and render with Blender")
opts = args.parse_args()
if opts.editor and (root / "Content/ST01").exists():
    args.error("Content/ST01 already exists. Use a clean checkout.")
out = root / "Saved/Source"
out.mkdir(parents=True, exist_ok=True)
subprocess.run([opts.godot, "--headless", "--path", str(root.parent / "level-me-3d"),
                "--script", str(root / "Tools/stages.gd"), "--", str(out)],
               check=True, timeout=90)
for script in (["prepare", "preview"] if opts.preview else ["prepare"]):
    subprocess.run([opts.blender, "--background", "--factory-startup", "--python-exit-code",
                    "1", "-P", str(root / f"Tools/{script}.py")], check=True)
subprocess.run([sys.executable, str(root / "Tools/verify.py")], check=True)
if opts.editor:
    subprocess.run([str(opts.editor.resolve()), str(root / "LevelMe.uproject"),
                    "-unattended", "-nosplash", "-NoP4",
                    f"-ExecutePythonScript={root / 'Tools/build_level.py'}"], check=True)
    log = root / "Saved/Logs/LevelMe.log"
    if (not all((root / f"Content/ST01/{level}.umap").is_file()
                for level in ("Sanctum", "CrimsonEyes", "NightPredator"))
            or "LEVEL_ME_LEVELS_SAVED" not in log.read_text(errors="replace")):
        raise SystemExit(f"Stage generation incomplete. Check {log}")
