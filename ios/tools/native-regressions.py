#!/usr/bin/env python3
"""Static contracts and numerical model checks; optionally run the real Swift CAT1 parser.

python3 ios/tools/native-regressions.py
python3 ios/tools/native-regressions.py --swift  # requires Swift, runs actual Pack
The static checks do not compile Metal, SwiftUI, UIKit or RealityKit.
"""
import ctypes
import json
import math
from pathlib import Path
import re
import struct
import subprocess
import sys
import tempfile
import unittest

APP = Path(__file__).resolve().parent.parent / "JerusalemCat"
def source(path):
    return (APP / path).read_text()

def f32(value):
    return struct.unpack("<f", struct.pack("<f", value))[0]

class Contracts(unittest.TestCase):
    def test_observation_bindings(self):
        # An accessor macro can decorate one binding only. Tuple types are valid.
        for path in APP.rglob("*.swift"):
            for n, line in enumerate(path.read_text().splitlines(), 1):
                if "@ObservationIgnored" not in line:
                    continue
                code = line.split("//", 1)[0]
                self.assertNotRegex(code, r",\s*\w+\s*(?::[^=,]+)?=", f"{path}:{n}")
        for name in ("hourSkyQuarter", "hourSkyMaking", "field", "nearClip"):
            self.assertRegex(source("App/Game.swift"), rf"@ObservationIgnored private var {name}\b")

    def test_courtyard_route_data(self):
        data = APP.parent / "Data"
        life = json.loads((data / "Life.json").read_text())
        city = json.loads((data / "Nahlaot.json").read_text())
        start = life["start"]
        roofs = [p for p in life["kittens"] if p[1] > start[1] + 2]
        goal = min(roofs, key=lambda p: math.dist(start, p))
        self.assertEqual(life["kittens"].index(goal), 1)
        x, y, z = goal
        def contains(poly):
            return sum((b > z) != (d > z) and x < a + (c-a)*(z-b)/(d-b)
                       for (a,b),(c,d) in zip(poly, poly[1:] + poly[:1])) % 2
        self.assertTrue(any(contains(h["p"]) and abs(h["top"] - y) < 0.1 for h in city["houses"]))
        limit = float(re.search(r"tallest: Float = ([0-9.]+)", source("Gameplay/Walker.swift"))[1])
        self.assertLess(y - start[1], limit)
        self.assertLess(math.dist(start, goal), 30)
        self.assertTrue(all(math.dist(start, s["at"]) > 3 for s in life["spots"]))

    def test_shader_modes(self):
        metal = source("Surfaces.metal")
        self.assertIn("return floor(look.w);", metal)
        self.assertNotRegex(metal, r"(?:look\.w|custom_parameter\(\)\.w)\s*[<>]")
        for mode in range(3):
            for bearing in range(3600):
                for height in (50, 500, 950):
                    packed = f32(mode + f32((bearing * 1000 + height) / 3600000))
                    self.assertEqual(math.floor(packed), mode)
        self.assertEqual(math.floor(f32(1.611307)), 1)

    def test_smoothstep_edges(self):
        for a, b in re.findall(r"smoothstep\((-?\d+(?:\.\d+)?),\s*(-?\d+(?:\.\d+)?),", source("Surfaces.metal")):
            self.assertLess(float(a), float(b))

    def test_cloth_layout(self):
        class Cloth(ctypes.Structure):
            _fields_ = [(name, ctypes.c_float * count) for name, count in
                        (("place", 3), ("normal", 3), ("uv", 2), ("uv1", 2), ("colour", 4), ("pad", 2))]
        self.assertEqual(Cloth.colour.offset, 40)
        self.assertEqual(ctypes.sizeof(Cloth), 64)
        for path in ("Rendering/Things.swift", "Rendering/CourseThings.swift"):
            text = source(path)
            self.assertIn(".color, format: .float4, offset: 40", text)
            self.assertIn("MemoryLayout<ClothPoint>.stride", text)

    def test_sky_and_open_guards(self):
        world = source("Rendering/World.swift")
        self.assertIn('sky.components[ModelComponent.self]?.materials = [material("sky")]', world)
        self.assertIn("guard !clockHeld, heldHour == nil else { continue }", world)
        game = source("App/Game.swift")
        self.assertIn("sceneGeneration == generation", game)
        self.assertIn("near != nearClip", game)

    def test_touch_and_accessibility_contracts(self):
        pad = source("App/TouchPad.swift")
        self.assertIn("if mode == .tilt { touch(); return }", pad)
        self.assertIn("touches.contains(finger) { cancelTouches() }", pad)
        self.assertIn("last = .up; hop()", pad)
        self.assertIn("game.hud.kittens.nonzeroBitCount", source("App/GameView.swift"))

def swift_pack():
    world = source("Rendering/World.swift")
    pack = world[world.index("struct Pack: Sendable"):world.index("\nenum Files {")]
    tests = r'''
func set(_ value: UInt32, at: Int, in data: inout Data) {
    for i in 0..<4 { data[at+i] = UInt8(truncatingIfNeeded: value >> (i*8)) }
}
func rejected(_ data: Data) throws {
    do { _ = try Pack(data); fatalError("accepted malformed pack") }
    catch Pack.Wrong.file {}
}
var valid = Data(repeating: 0, count: 8 + 64 + 3 * 44 + 12)
valid.replaceSubrange(0..<4, with: "CAT1".utf8)
set(1, at: 4, in: &valid)
set(3, at: 36, in: &valid)
set(3, at: 44, in: &valid)
let parsed = try Pack(valid)
precondition(parsed.pieces[0].points == 72..<204)
precondition(parsed.pieces[0].indices == 204..<216)
try rejected(Data(valid.prefix(10)))
let malformed: [(Int, UInt32)] = [(4, UInt32.max), (32, 8), (36, UInt32.max), (40, 9), (44, 4), (48, Float.nan.bitPattern)]
for (byte, value) in malformed {
    var bad = valid; set(value, at: byte, in: &bad); try rejected(bad)
}
print("Actual Swift Pack: valid and 7 malformed inputs passed")
'''
    with tempfile.TemporaryDirectory() as tmp:
        file = Path(tmp) / "main.swift"
        file.write_text("import Foundation\ntypealias V3 = SIMD3<Float>\n" + pack + tests)
        subprocess.run(["swift", str(file)], check=True)

if __name__ == "__main__":
    result = unittest.main(argv=[sys.argv[0]], exit=False)
    if not result.result.wasSuccessful():
        sys.exit(1)
    if "--swift" in sys.argv:
        swift_pack()
