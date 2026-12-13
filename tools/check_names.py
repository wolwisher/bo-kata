#!/usr/bin/env python3
"""Static check: every name used with WaitForChild / FindFirstChild in src/ must exist in the built
place (BoKata.rbxlx), be created by a script at runtime (.Name = "..."), or be a standard Roblox name.
Catches typos that would make a script wait forever in Studio. Run after `rojo build`."""
import glob, os, re, sys
import xml.etree.ElementTree as ET

ROOT = os.path.join(os.path.dirname(__file__), "..")
STANDARD = {"PlayerGui", "HumanoidRootPart", "Humanoid", "Head", "RightHand", "Right Arm", "RightGripAttachment",
            "LeftHand", "UpperTorso", "Torso", "Animate", "leaderstats", "PlayerScripts", "Backpack"}

names = set()
tree = ET.parse(os.path.join(ROOT, "BoKata.rbxlx"))
for item in tree.iter("Item"):
    names.add(item.get("class"))
    props = item.find("Properties")
    if props is not None:
        for p in props:
            if p.get("name") == "Name" and p.text:
                names.add(p.text)

used, created = {}, set()
for path in glob.glob(os.path.join(ROOT, "src", "**", "*.luau"), recursive=True):
    if "Vendor" in path:
        continue
    text = open(path).read()
    # Class lookups (FindFirstChildWhichIsA) and names built with .. are skipped.
    for m in re.finditer(r':(?:WaitForChild|FindFirstChild)\("([^"]+)"(\s*\.\.)?', text):
        if m.group(2):
            continue
        used.setdefault(m.group(1), set()).add(os.path.relpath(path, ROOT))
    for m in re.finditer(r'\.Name\s*=\s*"([^"]+)"', text):
        created.add(m.group(1))
    for m in re.finditer(r'Instance\.new\("(\w+)"\)', text):
        created.add(m.group(1))

missing = {n: f for n, f in used.items() if n not in names and n not in created and n not in STANDARD}
for n, files in sorted(missing.items()):
    print(f"missing: {n!r} used in {', '.join(sorted(files))}")
print(f"Name check: {len(used)} names looked up, {len(missing)} missing")
sys.exit(1 if missing else 0)
