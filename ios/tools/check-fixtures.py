"""Validate recorded inputs and the GPU skinning asset without an Apple SDK."""
from pathlib import Path
import json
import math
import struct

ios = Path(__file__).resolve().parents[1]

def require(ok, message):
    if not ok:
        raise ValueError(message)

def body(data):
    magic, count = struct.unpack_from("<4sI", data)
    require(magic == b"BODY" and count == 10, "expected hero and four coats")
    pos = 8 + 8 * count
    for part in range(count):
        vertices, indices = struct.unpack_from("<II", data, 8 + part * 8)
        end = pos + vertices * 32
        require(vertices and indices and indices % 3 == 0 and end + indices * 4 <= len(data), f"part {part} range")
        for bone in range(20, 24):
            require(max(data[pos + bone:end:32]) < 28, f"part {part} bone")
        require(max(struct.unpack_from(f"<{indices}I", data, end)) < vertices, f"part {part} index")
        pos = end + indices * 4
    require(pos == len(data), "unexpected body trailer")
    print(f"BODY: {count} parts, {pos} bytes")

def runs():
    expected = {(n, mode) for n in range(12) for mode in ("stick", "swipe", "tilt")}
    steps = 0
    damage = [0, 0, 0]
    for file in sorted((ios / "tools/linux/runs").glob("*.json")):
        r = json.loads(file.read_text())
        key = (r["course"], r["how"])
        require(key in expected and file.stem == f"{key[0]}-{key[1]}", file.name)
        expected.remove(key)
        n, every = r["steps"], r["every"]
        require(n > 0 and every > 0 and len(r["places"]) >= 3 * ((n + every - 1) // every), file.name)
        require(all(math.isfinite(x) for x in r["places"]), file.name)
        require(r["presses"][0][0] == 0 and r["score"], file.name)
        last = -1
        for row in r["presses"]:
            require(len(row) in (6, 8) and last < row[0] < n and all(math.isfinite(x) for x in row), file.name)
            last = row[0]
        steps += n
        for t, event in r["events"]:
            require(0 <= t < n, file.name)
            if event in ("fall", "splash"):
                for width in (1, 2, 3):
                    damage[width-1] += width - t % width
    require(not expected, str(expected))
    print(f"36 recordings, {steps} steps. Damage calls if accumulated events are reread in groups of 1/2/3: {damage}")
    print("Fixture validation only. Run the Swift player for replay parity.")

if __name__ == "__main__":
    body((ios / "Data/cat.body").read_bytes())
    runs()
