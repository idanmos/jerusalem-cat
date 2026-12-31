# audit.py : the checks that need no Xcode and no device, in one place.
#   python3 ios/tools/audit.py
# Duplicate Swift basenames (Xcode refuses them in synchronized folders),
# emptied leftover files, the 36 recordings present, every text in both
# languages (texts.py --check), word contrast (contrast.py).
# Agent: Pixel (Muse by Meta).
import collections, pathlib, subprocess, sys
root = pathlib.Path(__file__).resolve().parents[2]
swift = sorted((root / "ios/JerusalemCat").rglob("*.swift"))
names = collections.Counter(p.name for p in swift)
bad = [n for n, c in names.items() if c > 1]
empty = [str(p.relative_to(root)) for p in swift if p.stat().st_size < 20]
runs = sorted((root / "ios/tools/linux/runs").glob("*.json"))
print(f"swift files {len(swift)}, duplicate names {bad or 'none'}, emptied {empty or 'none'}")
print(f"recordings {len(runs)} (want 36; replay needs swiftc, not run here)")
ok = not bad and not empty and len(runs) == 36
for tool in ("texts.py", "contrast.py"):
    args = [sys.executable, str(root / "ios/tools" / tool)] + (["--check"] if tool == "texts.py" else [])
    r = subprocess.run(args, capture_output=True, text=True)
    print(tool, "OK" if r.returncode == 0 else "FAIL", (r.stdout.strip().splitlines() or [""])[-1])
    ok = ok and r.returncode == 0
sys.exit(0 if ok else 1)
