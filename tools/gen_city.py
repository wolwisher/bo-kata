#!/usr/bin/env python3
"""Generates src/map/City.model.json: 20 rooftops around open streets (PLAN.md "Build the city").

Each building has a roof, a yellow launch pad (tag LaunchZone, attribute RooftopId), a ladder
(TrussPart, climbable) and a zip line down to the street (tag ZipLine, attributes Start/End).
Re-run after changing the numbers below:  python3 tools/gen_city.py
"""
import json, os, random

COLS, ROWS = 5, 4           # 20 rooftops
FOOTPRINT = 30              # building width/depth (studs)
STREET = 26                 # street width between buildings
MIN_H, MAX_H = 24, 48       # building heights (even numbers, for TrussPart sizing)
PAD = 12                    # launch pad size
SEED = 7

COLORS = [
    [0.95, 0.55, 0.45], [0.98, 0.78, 0.38], [0.55, 0.78, 0.95], [0.68, 0.88, 0.55],
    [0.92, 0.62, 0.82], [0.98, 0.9, 0.62], [0.6, 0.7, 0.95], [0.95, 0.7, 0.5],
]

def v3(x, y, z): return [round(x, 3), round(y, 3), round(z, 3)]

def part(name, size, pos, color, material="SmoothPlastic", cls="Part", extra=None, tags=None, attrs=None, children=None):
    props = {"Anchored": True, "Size": v3(*size), "Position": v3(*pos), "Color": color, "Material": material,
             "TopSurface": "Smooth", "BottomSurface": "Smooth"}
    if extra: props.update(extra)
    if tags: props["Tags"] = tags
    node = {"name": name, "className": cls, "properties": props}
    if attrs: node["attributes"] = attrs
    if children: node["children"] = children
    return node

rng = random.Random(SEED)
pitch = FOOTPRINT + STREET
buildings = []
rid = 0
for j in range(ROWS):
    for i in range(COLS):
        rid += 1
        bx = (i - (COLS - 1) / 2) * pitch
        bz = (j - (ROWS - 1) / 2) * pitch
        h = rng.randrange(MIN_H, MAX_H + 1, 2)
        color = COLORS[(rid - 1) % len(COLORS)]
        top = h + 1  # roof slab is 1 stud thick on top of the building
        kids = [
            part("Building", (FOOTPRINT, h, FOOTPRINT), (bx, h / 2, bz), color, "Brick"),
            part("Roof", (FOOTPRINT, 1, FOOTPRINT), (bx, h + 0.5, bz), [0.86, 0.84, 0.8], "Concrete",
                 tags=["Rooftop"], attrs={"RooftopId": rid}),
            part("LaunchPad", (PAD, 0.2, PAD), (bx, top + 0.1, bz), [1, 0.8, 0.2], "Neon",
                 extra={"CanCollide": False, "CanQuery": False, "CanTouch": False, "Transparency": 0.6},
                 tags=["LaunchZone"], attrs={"RooftopId": rid}),
            # Ladder on the -Z face (TrussParts are climbable).
            part("Ladder", (2, h + 2, 2), (bx - 6, (h + 2) / 2, bz - FOOTPRINT / 2 - 1), [0.45, 0.32, 0.22],
                 "Wood", cls="TrussPart"),
        ]
        # Zip line from the +X/+Z roof corner down along the street.
        start = (bx + FOOTPRINT / 2 + 1.5, top + 3, bz + FOOTPRINT / 2 + 1.5)  # just past the roof edge
        end = (bx + FOOTPRINT / 2 + STREET / 2, 3, bz + FOOTPRINT / 2 + 40)
        dx, dy, dz = end[0] - start[0], end[1] - start[1], end[2] - start[2]
        length = (dx * dx + dy * dy + dz * dz) ** 0.5
        mid = ((start[0] + end[0]) / 2, (start[1] + end[1]) / 2, (start[2] + end[2]) / 2)
        kids.append(part("ZipStart", (1.2, 4, 1.2), (bx + FOOTPRINT / 2 - 1, top + 2, bz + FOOTPRINT / 2 - 1), [0.3, 0.3, 0.35], "Metal",
                         tags=["ZipLine"],
                         attrs={"Start": {"Vector3": v3(*start)}, "End": {"Vector3": v3(*end)}},
                         children=[{"name": "Prompt", "className": "ProximityPrompt",
                                    "properties": {"ActionText": "Zip down", "ObjectText": "Zip line",
                                                   "MaxActivationDistance": 10, "RequiresLineOfSight": False,
                                                   "HoldDuration": 0, "KeyboardKeyCode": "Q",
                                                   "GamepadKeyCode": "ButtonY"}}]))
        kids.append({"name": "ZipCable", "className": "Part", "properties": {
            "Anchored": True, "CanCollide": False, "CanQuery": False, "CanTouch": False,
            "Shape": "Cylinder", "Size": v3(length, 0.25, 0.25), "Color": [0.2, 0.2, 0.2], "Material": "Metal",
            "CFrame": {"CFrame": {"position": v3(*mid), "orientation": None}}}, "_dir": (dx, dy, dz)})
        kids.append(part("ZipEnd", (1.2, 4, 1.2), (end[0], 2, end[2]), [0.3, 0.3, 0.35], "Metal"))
        buildings.append({"name": f"Rooftop{rid:02d}", "className": "Model", "children": kids})

def cframe_x_along(mid, d):
    """CFrame whose X axis points along d (cylinders run along X)."""
    import math
    l = math.sqrt(sum(c * c for c in d))
    x = [c / l for c in d]
    up = [0, 1, 0]
    # z = x × up, y = z × x
    z = [x[1] * up[2] - x[2] * up[1], x[2] * up[0] - x[0] * up[2], x[0] * up[1] - x[1] * up[0]]
    zl = math.sqrt(sum(c * c for c in z)); z = [c / zl for c in z]
    y = [z[1] * x[2] - z[2] * x[1], z[2] * x[0] - z[0] * x[2], z[0] * x[1] - z[1] * x[0]]
    # Rojo explicit CFrame: {"position": [...], "orientation": [[r00,r01,r02],[r10,r11,r12],[r20,r21,r22]]} as row vectors
    rot = [[x[0], y[0], z[0]], [x[1], y[1], z[1]], [x[2], y[2], z[2]]]
    return {"CFrame": {"position": v3(*mid), "orientation": [[round(c, 5) for c in row] for row in rot]}}

for b in buildings:
    for k in b["children"]:
        if "_dir" in k:
            k["properties"]["CFrame"] = cframe_x_along(k["properties"]["CFrame"]["CFrame"]["position"], k.pop("_dir"))

# E7-2 duel ring east of the city: two towers facing each other, each with a duel launch pad
# (tag LaunchZone, attribute DuelPad = 1 or 2). DuelService puts the two duellers on them.
RING_X = COLS * pitch / 2 + STREET / 2 + 70
RING_GAP, TOWER_H, TOWER_W = 56, 40, 16
duel_children = [
    part("RingFloor", (0.4, 96, 96), (RING_X, 0.3, 0), [1, 0.5, 0.2], "Neon", cls="Part",
         extra={"Shape": "Cylinder", "CFrame": {"CFrame": {"position": v3(RING_X, 0.3, 0),
                "orientation": [[0, -1, 0], [1, 0, 0], [0, 0, 1]]}}}),
    part("RingInner", (0.5, 90, 90), (RING_X, 0.35, 0), [0.25, 0.2, 0.3], "Slate", cls="Part",
         extra={"Shape": "Cylinder", "CFrame": {"CFrame": {"position": v3(RING_X, 0.35, 0),
                "orientation": [[0, -1, 0], [1, 0, 0], [0, 0, 1]]}}}),
]
for n, z in ((1, -RING_GAP / 2), (2, RING_GAP / 2)):
    duel_children.append(part(f"Tower{n}", (TOWER_W, TOWER_H, TOWER_W), (RING_X, TOWER_H / 2, z), [0.35, 0.25, 0.45], "Brick"))
    duel_children.append(part(f"DuelPad{n}", (10, 0.4, 10), (RING_X, TOWER_H + 0.2, z), [1, 0.55, 0.2], "Neon",
                              tags=["LaunchZone"], attrs={"DuelPad": n}))
for k in ("RingFloor", "RingInner"):
    for c in duel_children:
        if c["name"] == k:
            c["properties"].pop("Position")

half_w = RING_X + 70
half_d = ROWS * pitch / 2 + 60
city = {
    "className": "Folder",
    "children": [
        part("Ground", (half_w * 2, 1, half_d * 2), (0, -0.5, 0), [0.36, 0.55, 0.27], "Grass"),
        part("Streets", (COLS * pitch + STREET, 0.2, ROWS * pitch + STREET), (0, 0.1, 0), [0.32, 0.32, 0.36], "Asphalt"),
        {"name": "StreetSpawn", "className": "SpawnLocation", "properties": {
            "Anchored": True, "Size": v3(8, 1, 8), "Position": v3(0, 0.5, 0), "Neutral": True, "Duration": 0,
            "Color": [0.2, 0.6, 1], "Material": "SmoothPlastic", "TopSurface": "Smooth"}},
        {"name": "Rooftops", "className": "Folder", "children": buildings},
        {"name": "DuelRing", "className": "Folder", "children": duel_children},
        # E8-3 weekly board at the south edge, its back face toward the city (LeaderboardService adds the SurfaceGui).
        part("CutsBoard", (36, 24, 1), (0, 16, -(ROWS * pitch / 2 + STREET / 2 + 24)), [0.12, 0.12, 0.18]),
        part("CutsBoardPostL", (1.5, 4, 1.5), (-15, 2, -(ROWS * pitch / 2 + STREET / 2 + 24)), [0.3, 0.3, 0.32], "Metal"),
        part("CutsBoardPostR", (1.5, 4, 1.5), (15, 2, -(ROWS * pitch / 2 + STREET / 2 + 24)), [0.3, 0.3, 0.32], "Metal"),
    ],
}
out = os.path.join(os.path.dirname(__file__), "..", "src", "map", "City.model.json")
with open(out, "w") as f:
    json.dump(city, f, indent=1)
print(f"wrote {out}: {len(buildings)} rooftops")
