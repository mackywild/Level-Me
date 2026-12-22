"""Reject malformed, collapsed or incorrectly timed inputs before UE imports anything."""
import json
import struct
from pathlib import Path


def verify(path, stage):
    raw = path.read_bytes()
    magic, version, length, size, kind = struct.unpack_from("<4sIII4s", raw)
    if (magic, version, length, kind) != (b"glTF", 2, len(raw), b"JSON"):
        raise ValueError(f"Invalid GLB header: {path}")
    data = json.loads(raw[20:20+size])
    mesh, = data["meshes"]
    if stage:
        boxes = [data["accessors"][p["attributes"]["POSITION"]] for p in mesh["primitives"]]
        for i, minimum in enumerate((16, 5)):
            span = max(b["max"][i] for b in boxes) - min(b["min"][i] for b in boxes)
            if span < minimum:
                raise ValueError(f"Collapsed stage axis {i}: {path}")
    else:
        skin, = data["skins"]
        clip, = data["animations"]
        joints = {data["nodes"][i]["name"] for i in skin["joints"]}
        if len(joints) != 11 or not {"Head", "RightFore", "Pelvis"} <= joints:
            raise ValueError(f"Invalid rig: {path}")
        for sampler in clip["samplers"]:
            times = data["accessors"][sampler["input"]]
            if abs(times["max"][0] - times["min"][0] - 4) > .001:
                raise ValueError(f"Invalid clip duration: {path}")


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[1]
    verify(root.parent / "level-me-3d/st01.glb", True)
    for name in ("hero", "trial", "baldo", "gilbert", "st02", "st03"):
        verify(root / f"Saved/Source/{name}.glb", name.startswith("st"))
    print("UE_SOURCE_OK")
