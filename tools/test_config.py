#!/usr/bin/env python3
"""Runs tests/config_test.luau against src/shared/Config.luau with stand-ins for Roblox globals
(Color3, Enum), since the Luau CLI has neither those nor file reading. Usage: python3 tools/test_config.py LUAU"""
import os, subprocess, sys, tempfile

root = os.path.join(os.path.dirname(__file__), "..")
luau = sys.argv[1] if len(sys.argv) > 1 else "luau"
config = open(os.path.join(root, "src", "shared", "Config.luau")).read().replace("--!strict", "", 1)
test = open(os.path.join(root, "tests", "config_test.luau")).read()
shim = """
local Color3 = { fromRGB = function(r, g, b) return { kind = "Color3", r = r, g = g, b = b } end,
                 new = function(r, g, b) return { kind = "Color3", r = r, g = g, b = b } end }
local enumMeta = {}
enumMeta.__index = function(t, k) local v = setmetatable({ Name = k }, enumMeta); rawset(t, k, v); return v end
local Enum = setmetatable({}, enumMeta)
local Config = (function()
"""
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
    f.write(shim + config + "\nend)()\n" + test)
    path = f.name
result = subprocess.run([luau, path])
os.unlink(path)
sys.exit(result.returncode)
