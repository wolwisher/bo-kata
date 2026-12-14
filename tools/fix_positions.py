"""Rojo writes a part's "Position" into the place file, but Roblox only loads "CFrame",
so every part came out at the centre of the map. This turns each part's Position into a
CFrame (no rotation) in the built place file. Run after `rojo build`.
Usage: python3 tools/fix_positions.py Place.rbxlx"""
import re, sys

path = sys.argv[1]
src = open(path, encoding="utf-8").read()
pat = re.compile(r'<Vector3 name="Position">\s*<X>([^<]*)</X>\s*<Y>([^<]*)</Y>\s*<Z>([^<]*)</Z>\s*</Vector3>')
count = 0

def fix(props: str) -> str:
    global count
    if 'name="CFrame"' in props:
        return pat.sub("", props)
    def rep(m):
        global count
        count += 1
        x, y, z = m.groups()
        return (f'<CoordinateFrame name="CFrame"><X>{x}</X><Y>{y}</Y><Z>{z}</Z>'
                "<R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12>"
                "<R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>")
    return pat.sub(rep, props)

out = re.sub(r"<Properties>.*?</Properties>", lambda m: fix(m.group(0)), src, flags=re.S)
open(path, "w", encoding="utf-8").write(out)
left = len(pat.findall(out))
print(f"fix_positions: {count} parts given a CFrame, {left} Position values left")
sys.exit(1 if left else 0)
