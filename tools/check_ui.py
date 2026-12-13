#!/usr/bin/env python3
"""E11-2: every button in the StarterGui layouts must be at least 44 px tall and wide on the
smallest supported phone screen. Scale sizes are measured against that screen (and any
UISizeConstraint on the way). Exit code 1 if a button is too small."""
import glob, json, os, sys

MIN = 44
SCREEN = (667, 375)  # small landscape phone (iPhone SE class), in points

def size_px(props, parent):
    s = props.get("Size", {}).get("UDim2")
    if not s:
        return parent
    (xs, xo), (ys, yo) = s
    return (xs * parent[0] + xo, ys * parent[1] + yo)

def walk(node, parent, path, problems):
    props = node.get("properties", {})
    size = size_px(props, parent)
    for child in node.get("children", []):
        if child.get("className") == "UISizeConstraint":
            mx = child["properties"].get("MaxSize", {}).get("Vector2")
            if mx:
                size = (min(size[0], mx[0]), min(size[1], mx[1]))
    name = path + "/" + node.get("name", "?")
    if node.get("className") in ("TextButton", "ImageButton"):
        if size[0] < MIN or size[1] < MIN:
            problems.append(f"{name}: {size[0]:.0f}x{size[1]:.0f}px")
    for child in node.get("children", []):
        walk(child, size, name, problems)

root = os.path.join(os.path.dirname(__file__), "..", "src", "gui")
problems = []
count = 0
for path in sorted(glob.glob(os.path.join(root, "*.model.json"))):
    tree = json.load(open(path))
    tree.setdefault("name", os.path.basename(path).split(".")[0])
    walk(tree, SCREEN, "", problems)
    count += 1
if problems:
    print("Buttons under 44 px:\n  " + "\n  ".join(problems))
    sys.exit(1)
print(f"UI check: all buttons >= {MIN}px in {count} layouts at {SCREEN[0]}x{SCREEN[1]}")
