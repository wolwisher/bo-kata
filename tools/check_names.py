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
    # Names created in a loop: for _, name in { "A", "B" } do ... .Name = name
    for m in re.finditer(r'for _, name in \{([^}]*)\} do', text):
        created.update(re.findall(r'"([^"]+)"', m.group(1)))

missing = {n: f for n, f in used.items() if n not in names and n not in created and n not in STANDARD}
for n, files in sorted(missing.items()):
    print(f"missing: {n!r} used in {', '.join(sorted(files))}")
print(f"Name check: {len(used)} names looked up, {len(missing)} missing")

# Path check: follow `local v = base:WaitForChild("A"):WaitForChild("B")` chains from known roots and
# make sure each child really is under that parent in the place file.
def build(item):
    node = {}
    for child in item.findall("Item"):
        props = child.find("Properties")
        name = next((p.text for p in props if p.get("name") == "Name"), None) if props is not None else None
        node[name] = build(child)
    return node
place = {}
for top in tree.getroot().findall("Item"):
    props = top.find("Properties")
    name = next((p.text for p in props if p.get("name") == "Name"), top.get("class"))
    place[name] = build(top)
place.setdefault("Workspace", place.get("Workspace", {}))

ROOTS = {"ReplicatedStorage": ["ReplicatedStorage"], "ServerStorage": ["ServerStorage"], "Lighting": ["Lighting"],
         "playerGui": ["StarterGui"]}
chain_re = re.compile(r'local\s+(\w+)\s*=\s*(\w+)((?::WaitForChild\("[^"]+"\))+)')
step_re = re.compile(r':WaitForChild\("([^"]+)"\)')
bad = 0
for path in glob.glob(os.path.join(ROOT, "src", "**", "*.luau"), recursive=True):
    if "Vendor" in path:
        continue
    text = open(path).read()
    known = dict(ROOTS)
    known["player"] = ["<player>"]
    if "script.Parent" in text and "/server/" in path:
        known["Server"] = ["ServerScriptService", "Server"]
    for m in chain_re.finditer(text):
        var, base, steps = m.group(1), m.group(2), step_re.findall(m.group(3))
        if base not in known:
            continue
        where = list(known[base])
        if where == ["<player>"]:
            if steps[0] != "PlayerGui":
                continue
            where, steps = ["StarterGui"], steps[1:]
        node = place
        ok = True
        for part in where:
            node = node.get(part, {})
        for step in steps:
            if step not in node:
                if node:  # only judge parents we know from the place file
                    print(f"path: {'.'.join(where)} has no child {step!r} ({os.path.relpath(path, ROOT)})")
                    bad += 1
                ok = False
                break
            node = node[step]
            where.append(step)
        if ok:
            known[var] = where
print(f"Path check: {bad} problems")
sys.exit(1 if missing or bad else 0)
