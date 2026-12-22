"""Run from a terminal outside the editor. All paths are project-relative."""
import argparse
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
args = argparse.ArgumentParser()
args.add_argument("--editor", type=Path, help="Path to UnrealEditor or UnrealEditor.exe")
args.add_argument("--blender", default="blender")
args.add_argument("--preview", action="store_true", help="Validate and render with Blender")
opts = args.parse_args()
if opts.editor and (root / "Content/ST01").exists():
    args.error("Content/ST01 already exists. Use a clean checkout.")
for script in (["prepare", "preview"] if opts.preview else ["prepare"]):
    subprocess.run([opts.blender, "--background", "--factory-startup", "--python-exit-code",
                    "1", "-P", str(root / f"Tools/{script}.py")], check=True)
if opts.editor:
    subprocess.run([str(opts.editor.resolve()), str(root / "LevelMe.uproject"),
                    "-unattended", "-nosplash", "-NoP4",
                    f"-ExecutePythonScript={root / 'Tools/build_level.py'}"], check=True)
    log = root / "Saved/Logs/LevelMe.log"
    if (not (root / "Content/ST01/Sanctum.umap").is_file()
            or "LEVEL_ME_ST01_SAVED" not in log.read_text(errors="replace")):
        raise SystemExit(f"ST01 generation incomplete. Check {log}")
