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
        self.assertIn("try await open(.roaming, waiting:", game)
        self.assertIn("screen == .map && chosen == site", game)
        self.assertIn('tab("Races", .races', source("Features/Map/MapScreen.swift"))
        self.assertIn("guard Save.order.contains(number)", game)
        self.assertNotIn("Start race", source("Features/Opening/OpeningView.swift"))
        data = APP.parent / "Data"
        numbers = {pin["number"] for pin in json.loads((data / "City.json").read_text())["courses"]}
        self.assertEqual(numbers, set(range(12)))
        for number in numbers:
            for path in [f"Courses/{number}.json", f"Places/{number}.mesh", f"Places/{number}.things"]:
                self.assertGreater((data / path).stat().st_size, 0, path)
        self.assertNotIn(".course(", source("Features/Map/MapScreen.swift"))
        self.assertNotIn("Album.pages(", source("Features/Album/AlbumView.swift"))
        self.assertIn("MapCredit(links: true)", source("Features/Map/MapScreen.swift"))

    def test_a_visit_knows_what_was_found(self):
        self.assertIn("found: save.album?.secrets ?? []", source("App/Game.swift"))
        self.assertIn("known: known, secrets: found)", source("App/Roaming.swift"))

    def test_roaming_models(self):
        import zlib
        raw = zlib.decompress((APP.parent / "Data/Places/loose.things").read_bytes(), -15)
        self.assertEqual(raw[:4], b"CAT1")
        count = struct.unpack_from("<I", raw, 4)[0]
        parts = [struct.unpack_from("<24s4I6f", raw, 8 + i*64) for i in range(count)]
        self.assertEqual({p[0].rstrip(b'\x00').decode().split(".")[1] for p in parts},
                         set("orange football pot jug bucket crate hanging-jug hanging-lamp hanging-sign chair tank spill-earth spill-water".split()))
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
        self.assertEqual(centers,6)  # four at the walls, two in the park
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
            near = clearance(x,z)
            self.assertTrue(near < .30 or near > .40)  # at a wall, or room behind it for a cat
            for end in ends:
                for reach in [.29,.30,.70]:
                    self.assertGreater(clearance(x+(end[0]-x)*2*reach,z+(end[2]-z)*2*reach),.14)
            checked += near < .30
        self.assertEqual(checked,4)
        self.assertIn("place.furnitureLanding(",source("Gameplay/Walker.swift"))

    def test_seat_edges_and_approach(self):
        # Numeric mirror of the projection, independent of the Swift harness.
        city = json.loads((APP.parent / "Data/Nahlaot.json").read_text())
        seats = [s for s in city["solids"] if s[3:] == [.2,.42]]
        place = source("World/Place.swift")
        self.assertIn("where !seatSamples.contains(i)",place)
        reach = float(re.search(r"let reach: Float = deliberate .* : ([0-9.]+)", place)[1])
        self.assertIn("supportsPaws(at: center",place)
        cases = 0
        for mid in seats:
            ends = [s for s in seats if abs(math.dist(mid[:3],s[:3])-.5)<.01]
            if len(ends)!=2:
                continue
            dx,dz = ends[0][0]-mid[0],ends[0][2]-mid[2]
            length = math.hypot(dx,dz)
            dx,dz = dx/length,dz/length
            for offset in [-.68,-.50,-.25,0,.25,.50,.68]:
                for angle in range(-60,61,10):
                    a = math.radians(angle)
                    # Approach from 55 cm away, aimed at this point on the plank.
                    x = offset - math.sin(a)*.55
                    z = .55*math.cos(a)
                    t = min(reach,z/math.cos(a))
                    goal = min(.40,max(-.40,x+t*math.sin(a)))
                    self.assertLessEqual(math.hypot(goal-x,z),reach)
                    self.assertLessEqual(abs((goal-x)*math.cos(a)-z*math.sin(a)),.34)
                    self.assertGreater((goal-x)*math.sin(a)+z*math.cos(a),.01)
                    for paw in [-.12,.12]:
                        for side in [-.055,.055]:
                            px = (goal+paw)*dx-side*dz
                            pz = (goal+paw)*dz+side*dx
                            self.assertLess(abs(px*dx+pz*dz),.72)
                            self.assertLess(abs(px*dz-pz*dx),.20)
                    cases += 1
        self.assertEqual(cases,6*91)

    def test_touch_hold_and_fast_fall(self):
        walker = source("Gameplay/Walker.swift")
        self.assertIn("previousY + 0.02",walker)
        self.assertIn("simd_dot(stick, original)",walker)
        # A full stick formerly walked off even from the center of a chair.
        for hz in [20,30,60,120]:
            v = x = 0
            for frame in range(hz):
                if frame/hz >= .18:
                    v += (4.8-v)*(1-math.exp(-7.5/hz))
                    x += v/hz
            self.assertGreater(x,.22)
            for cm in range(1,81):
                previous = cm/100
                current = previous-16/hz
                if current <= 0:
                    self.assertGreaterEqual(max(current+.5,previous+.02),0)

    def test_audio_start_order(self):
        game = source("App/Game.swift")
        feel = source("Services/Feel.swift")
        start = game[game.index("func start("):]   # whichever place is opened first, the listener comes after it
        self.assertLess(start.index("try await open("), start.index("content.audioListener = eye"))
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
        self.assertIn("holdingSeat = h.compact && mountInput != nil", walker)
        self.assertIn("stick: thumb",source("App/Roaming.swift"))
        self.assertIn("stick ?? wish",source("World/Life.swift"))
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

    def test_courtyard_ascent(self):
        data = json.loads((APP.parent/"Data/Nahlaot.json").read_text())
        code = source("World/CourtyardLedges.swift")
        stops = [(kind,*map(float,fields.split(","))) for kind,fields in
                 re.findall(r"Top\(\.(\w+),([^)]*)\)",code)]
        self.assertEqual(len(stops),9)
        self.assertEqual(stops[-1][0],"roof")
        facade = next(h for h in data["houses"] if [8.1,6] in h["p"] and [6.4,-21.1] in h["p"])
        rim = facade["top"]+facade["rim"]
        self.assertEqual(stops[-1][2],facade["top"])
        length = math.hypot(1.7,27.1)
        def point(u,d):
            return 8.1-(1.7*u+27.1*d)/length, 6+(-27.1*u+1.7*d)/length
        def smooth(a,b,t):
            t = min(1,max(0,(t-a)/(b-a)))
            return t*t*(3-2*t)
        def center(s):
            return (s[1],-.72 if s[0]=="roof" else s[3]/2,s[2])
        for s in stops[:-1]:
            self.assertGreater(min(s[3:5]),.60)
        g = data["ground"]
        _,u,y,depth,width,h = stops[0]
        for side in [-1,0,1]:
            for edge in [0,depth]:
                x,z = point(u+side*width/2,edge)
                x,z = (x-g["x"])/g.get("step",1),(z-g["z"])/g.get("step",1)
                i,j = int(x),int(z)
                ground = sum(g["h"][(j+b)*g["n"]+i+a]*abs(x-i-1+a)*abs(z-j-1+b)
                             for a in (0,1) for b in (0,1))
                self.assertLessEqual(y-h,ground)
                self.assertLess(y-ground,.5)
        # Sample both directions, including the actual roof parapet.
        pairs = list(zip(stops,stops[1:]))
        for left,right in pairs+[(b,a) for a,b in pairs]:
            u,d,y = center(left)
            v,e,z = center(right)
            self.assertLessEqual(math.hypot(v-u,e-d),1.62)
            self.assertLessEqual(abs(z-y),1.18)
            crest = 8.39 if min(d,e)<0 else max(y,z)+.16
            for i in range(101):
                t = i/100
                f = smooth(.24,.87,t)
                a,b = u+(v-u)*f,d+(e-d)*f
                h = y+(crest-y)*smooth(0,.43,t)
                h += (z-h)*smooth(.73,1,t)
                if -.24 <= b <= 0:
                    self.assertGreater(h,rim+.02)
                x,q = point(a,b)
                for obj in data["solids"]:
                    if obj[1]+(obj[4] if len(obj)>4 else 1.3) > h+.001:
                        self.assertGreater(math.hypot(x-obj[0],q-obj[2]),obj[3]+.14)
                for kind,pos,top,depth,width,thickness in stops[:-1]:
                    if abs(a-pos) < width/2 and 0 < b < depth:
                        self.assertTrue(h>=top-.001 or h+.28<top-thickness,(a,b,h,kind))
        self.assertIn("LedgeModels.make(tools.world)",source("App/Roaming.swift"))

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
    run_swift("import Foundation\ntypealias V3 = SIMD3<Float>\n" + pack + tests)

def run_swift(text):
    with tempfile.TemporaryDirectory() as tmp:
        file = Path(tmp) / "main.swift"
        file.write_text(text)
        subprocess.run(["swift", str(file)], check=True)

def swift_doorway():
    """The first screen on sixteen screens: what is pressed is big enough for a thumb, nothing lies over anything else, and all of it is inside the safe room."""
    stage = source("App/Stage.swift")
    eye = stage[stage.index("struct Eye {"):stage.index("\n/// The arrow to what comes next")]
    door = re.search(r"static let doorway = V2\(.*?\)", source("World/Life.swift")).group()
    tests = r'''
let screens: [(Float, Float, Float, Float, Float)] = [ // width, height, and what the system keeps at the top, on both sides and at the bottom
    (375, 667, 20, 0, 0), (390, 844, 47, 0, 34), (402, 874, 59, 0, 34), (440, 956, 62, 0, 34), (744, 1133, 24, 0, 20), (820, 1180, 24, 0, 20), (1032, 1376, 24, 0, 20), (700, 720, 0, 0, 0),
    (667, 375, 0, 0, 0), (844, 390, 0, 47, 21), (874, 402, 0, 59, 21), (956, 440, 0, 62, 21), (1180, 820, 24, 0, 20), (1376, 1032, 24, 0, 20), (1280, 800, 0, 0, 0), (1920, 1080, 60, 80, 60)]
for (width, height, top, side, bottom) in screens {
    Machine.isTV = width == 1920
    let shot = OpeningShot(aspect: width / height), k = shot.point * height
    var hung: [(OpeningShot.Thing, SIMD4<Float>)] = []
    for thing in OpeningShot.Thing.allCases {
        let p = shot.place(thing), at = shot.eye.seen(OpeningShot.on(p.u, p.v), aspect: shot.aspect), half = V2(p.wide, p.high) * k / 2
        let middle = V2((1 + at.x) / 2 * width, (1 + at.y) / 2 * height), r = SIMD4(lowHalf: middle - half, highHalf: middle + half), what = "\(thing) on \(width) x \(height): \(r)"
        precondition(r.x >= side && r.z <= width - side && r.y >= top && r.w <= height - bottom, "out of the room, " + what)
        if [.enter, .map, .album, .settings].contains(thing) { precondition(half.x >= 54 && half.y >= 29.5, "small, " + what) }
        for (other, o) in hung { precondition(r.x >= o.z || o.x >= r.z || r.y >= o.w || o.y >= r.w, "over \(other), " + what) }
        hung.append((thing, r))
    }
}
print("Actual Swift OpeningShot: nine things on \(screens.count) screens passed")
'''
    run_swift("import simd\ntypealias V2 = SIMD2<Float>\ntypealias V3 = SIMD3<Float>\nenum Life { " + door + " }\nenum Machine { static var isTV = false }\n" + eye + source("Features/Opening/OpeningShot.swift") + tests)

if __name__ == "__main__":
    result = unittest.main(argv=[sys.argv[0]], exit=False)
    if not result.result.wasSuccessful():
        sys.exit(1)
    if "--swift" in sys.argv:
        swift_pack()
        swift_doorway()
