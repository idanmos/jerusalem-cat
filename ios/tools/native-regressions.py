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
    def test_roaming_entry(self):
        game = source("App/Game.swift")
        self.assertIn("guard site == .roaming, screen != .loading", game)
        self.assertNotIn("Save.order", game)
        self.assertNotIn(".course(", source("Features/Map/MapScreen.swift"))
        self.assertNotIn("Album.pages(", source("Features/Album/AlbumView.swift"))
        self.assertIn("MapCredit(links: true)", source("Features/Map/MapScreen.swift"))

    def test_roaming_models(self):
        import zlib
        raw = zlib.decompress((APP.parent / "Data/Places/loose.things").read_bytes(), -15)
        self.assertEqual(raw[:4], b"CAT1")
        count = struct.unpack_from("<I", raw, 4)[0]
        parts = [struct.unpack_from("<24s4I6f", raw, 8 + i*64) for i in range(count)]
        self.assertEqual({p[0].rstrip(b'\x00').decode() for p in parts},
                         {"plain."+n for n in "orange football pot jug bucket crate hanging-jug hanging-lamp hanging-sign chair tank spill-earth spill-water".split()})
        indices = 8 + 64*count + sum(p[2] for p in parts)*44
        self.assertEqual(len(raw), indices + sum(p[4] for p in parts)*4)
        for name, start, size, first, length, *bounds in parts:
            self.assertTrue(all(map(math.isfinite, bounds)), name)
            self.assertEqual(length % 3, 0)
            self.assertLess(max(struct.unpack_from(f"<{length}I", raw, indices+4*first)), size)
            self.assertLessEqual(8+64*count+(start+size)*44, indices)

    def test_seat_samples(self):
        city = json.loads((APP.parent/"Data/Nahlaot.json").read_text())
        samples = [s for s in city["solids"] if s[3:] == [0.2,0.42]]
        centers = 0
        for mid in samples:
            ends = [q for q in samples if abs(math.dist(mid[:3],q[:3])-.5)<.01]
            if len(ends) != 2:
                continue
            centers += 1
            for end in ends:
                gap = [(x+y)/2 for x,y in zip(mid[:3], end[:3])]
                self.assertGreater(min(math.dist(gap,x[:3]) for x in samples), .20)
                self.assertLess(math.dist(gap,mid[:3]), .72)
        self.assertEqual(centers,4)
        self.assertIn("seat.covers(p)",source("World/Place.swift"))

    def test_wall_backed_seats(self):
        city = json.loads((APP.parent/"Data/Nahlaot.json").read_text())
        samples = [s for s in city["solids"] if s[3:] == [.2,.42]]
        def clearance(x, z):
            best = math.inf
            for house in city["houses"]:
                pts = house["p"]
                for (ax,az),(bx,bz) in zip(pts,pts[1:]+pts[:1]):
                    dx,dz = bx-ax,bz-az
                    t = max(0,min(1,((x-ax)*dx+(z-az)*dz)/(dx*dx+dz*dz or 1)))
                    best = min(best, math.hypot(x-ax-t*dx,z-az-t*dz))
            return best
        checked = 0
        for mid in samples:
            ends = [s for s in samples if abs(math.dist(mid[:3], s[:3])-.5)<.01]
            if len(ends)!=2:
                continue
            x,_,z = mid[:3]
            self.assertLess(clearance(x,z),.30)
            for end in ends:
                for reach in [.29,.30,.70]:
                    self.assertGreater(clearance(x+(end[0]-x)*2*reach,z+(end[2]-z)*2*reach),.14)
            checked += 1
        self.assertEqual(checked,4)
        self.assertIn("place.seatLanding(",source("Gameplay/Walker.swift"))

    def test_audio_start_order(self):
        game = source("App/Game.swift")
        feel = source("Services/Feel.swift")
        self.assertLess(game.index("try await open(.city)"), game.index("content.audioListener = eye"))
        self.assertIn("feel.begin(listener: eye)", game)
        self.assertNotIn(".playAudio(", feel[:feel.index("func begin(listener eye:")])
        begin = feel[feel.index("func begin(listener eye:"):feel.index("func update(")]
        self.assertLess(begin.index("guard ready"), begin.index("air.playAudio"))
        self.assertLess(begin.index("air.playAudio"), begin.index("begun = true"))
        self.assertIn("listener.isActive", feel)
        self.assertIn("air.scene === scene", feel)

    def test_mount_reach(self):
        walker = source("Gameplay/Walker.swift")
        self.assertIn("landing(aim, deliberate:", walker)
        self.assertIn("landingBrake = 0.18", walker)
        self.assertNotIn("way * 0.38, below: ceiling", walker)
        first, stride = map(float, re.search(r"way \* \(([0-9.]+) \+ Float\(i\) \* ([0-9.]+)", walker).groups())
        # Conservative inscribed circle on the narrowest crate. Even a rotated
        # seat must have support on both sides of a centered approach.
        for cm in range(16, 81):
            n = 3 if cm <= 60 else 5
            self.assertTrue(any(math.hypot(cm/100 - first - i*stride, .055) <= .16 for i in range(n)))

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
