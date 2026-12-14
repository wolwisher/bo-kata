#!/usr/bin/env python3
"""Generates StarterGui layouts for the Shop and Kite Book (src/gui/*.model.json).
Item rows/cards are cloned from the hidden Template by src/client/Menus.client.luau.
Buttons are at least 44 px (E11-2)."""
import json, os

def U2(xs, xo, ys, yo): return {"UDim2": [[xs, xo], [ys, yo]]}
def V2(x, y): return {"Vector2": [x, y]}
def UD(s, o): return {"UDim": [s, o]}
def corner(r=12): return {"name": "Corner", "className": "UICorner", "properties": {"CornerRadius": UD(0, r)}}
def node(name, cls, props, children=None):
    n = {"name": name, "className": cls, "properties": props}
    if children: n["children"] = children
    return n
def label(name, pos, size, text, font="GothamBold", align="Left", color=(1, 1, 1), extra=None):
    p = {"Position": pos, "Size": size, "BackgroundTransparency": 1, "Font": font, "Text": text,
         "TextScaled": True, "TextXAlignment": align, "TextColor3": list(color)}
    if extra: p.update(extra)
    return node(name, "TextLabel", p)
def button(name, pos, size, text, color, anchor=(0, 0)):
    return node(name, "TextButton", {"AnchorPoint": V2(*anchor), "Position": pos, "Size": size,
        "BackgroundColor3": list(color), "Font": "GothamBold", "Text": text, "TextScaled": True,
        "TextColor3": [0.1, 0.1, 0.1]}, [corner(10),
        node("Padding", "UIPadding", {"PaddingTop": UD(0.18, 0), "PaddingBottom": UD(0.18, 0),
                                       "PaddingLeft": UD(0, 6), "PaddingRight": UD(0, 6)})])

def panel(title, body_children):
    return node("Panel", "Frame", {"AnchorPoint": V2(0.5, 0.5), "Position": U2(0.5, 0, 0.5, 0),
        "Size": U2(0.9, 0, 0.82, 0), "BackgroundColor3": [0.1, 0.12, 0.18], "BackgroundTransparency": 0.05,
        "Active": True},  # Active: taps on the panel do not fall through to HUD buttons behind it
        [corner(16),
         node("SizeLimit", "UISizeConstraint", {"MaxSize": V2(720, 560)}),
         label("Title", U2(0, 16, 0, 10), U2(1, -96, 0, 40), title, "GothamBlack"),
         button("Close", U2(1, -10, 0, 8), U2(0, 48, 0, 48), "X", (0.95, 0.35, 0.3), anchor=(1, 0)),
         label("Message", U2(0, 16, 0, 54), U2(1, -32, 0, 24), "", "GothamMedium", color=(1, 0.85, 0.4)),
         *body_children])

def scroller(name, layout):
    return node(name, "ScrollingFrame", {"Position": U2(0, 12, 0, 84), "Size": U2(1, -24, 1, -96),
        "BackgroundTransparency": 1, "BorderSizePixel": 0, "ScrollBarThickness": 8,
        "AutomaticCanvasSize": "Y", "CanvasSize": U2(0, 0, 0, 0)}, [layout])

# Shop: a list of rows.
row = node("Template", "Frame", {"Visible": False, "Size": U2(1, -12, 0, 64),
    "BackgroundColor3": [0.16, 0.18, 0.26]}, [corner(10),
    node("Swatch", "Frame", {"Position": U2(0, 8, 0.5, -22), "Size": U2(0, 44, 0, 44),
         "BackgroundColor3": [1, 1, 1], "Rotation": 45}, [corner(6)]),
    label("ItemName", U2(0, 66, 0, 6), U2(0.5, -66, 0, 28), "Item"),
    label("Detail", U2(0, 66, 0, 34), U2(0.55, -66, 0, 22), "Detail", "GothamMedium", color=(0.8, 0.85, 0.95)),
    button("Action", U2(1, -8, 0.5, 0), U2(0, 132, 0, 48), "BUY", (1, 0.77, 0), anchor=(1, 0.5))])
shop = node("Shop", "ScreenGui", {"Enabled": False, "ResetOnSpawn": False, "ZIndexBehavior": "Sibling", "DisplayOrder": 5},
    [panel("Shop", [scroller("List", node("Layout", "UIListLayout", {"Padding": UD(0, 8), "SortOrder": "LayoutOrder"})), row])])
shop.pop("name")

# Kite Book: a grid of cards.
card = node("Template", "TextButton", {"Visible": False, "Text": "", "AutoButtonColor": True,
    "BackgroundColor3": [0.16, 0.18, 0.26]}, [corner(12),
    node("Swatch", "Frame", {"AnchorPoint": V2(0.5, 0), "Position": U2(0.5, 0, 0, 16), "Size": U2(0, 52, 0, 52),
         "BackgroundColor3": [1, 1, 1], "Rotation": 45}, [corner(6)]),
    label("ItemName", U2(0, 6, 0, 82), U2(1, -12, 0, 20), "???", align="Center"),
    label("Count", U2(0, 6, 0, 104), U2(1, -12, 0, 16), "", "GothamMedium", "Center", (0.8, 0.85, 0.95)),
    node("RarityBar", "Frame", {"Position": U2(0, 0, 1, -6), "Size": U2(1, 0, 0, 6), "BorderSizePixel": 0,
         "BackgroundColor3": [0.8, 0.8, 0.8]})])
book = node("KiteBook", "ScreenGui", {"Enabled": False, "ResetOnSpawn": False, "ZIndexBehavior": "Sibling", "DisplayOrder": 5},
    [panel("Kite Book", [scroller("Grid", node("Layout", "UIGridLayout", {"CellSize": U2(0, 118, 0, 132),
        "CellPadding": U2(0, 10, 0, 10), "SortOrder": "LayoutOrder", "HorizontalAlignment": "Center"})), card,
        # E7-3: gift mode (tap a kite, then a player)
        button("GiftButton", U2(1, -66, 0, 8), U2(0, 110, 0, 48), "🎁 GIFT", (1, 0.6, 0.75), anchor=(1, 0))])])
book.pop("name")
book["children"][0]["children"][2]["properties"]["Size"] = U2(1, -200, 0, 40)  # title leaves room for GIFT

# Capsule: odds list (filled by the client) and an OPEN button.
odds_row = node("Template", "TextLabel", {"Visible": False, "Size": U2(1, 0, 0, 26), "BackgroundTransparency": 1,
    "Font": "GothamBold", "Text": "Common 60%", "TextScaled": True, "TextXAlignment": "Left", "TextColor3": [1, 1, 1]})
capsule = node("Capsule", "ScreenGui", {"Enabled": False, "ResetOnSpawn": False, "ZIndexBehavior": "Sibling", "DisplayOrder": 5},
    [panel("Kite Capsule", [
        node("Odds", "Frame", {"Position": U2(0, 16, 0, 84), "Size": U2(0.5, -24, 1, -100), "BackgroundTransparency": 1},
             [node("Layout", "UIListLayout", {"Padding": UD(0, 6), "SortOrder": "LayoutOrder"})]),
        odds_row,
        label("Count", U2(0.5, 8, 0, 90), U2(0.5, -24, 0, 30), "You have 0 capsules", "GothamBold", "Center"),
        label("Result", U2(0.5, 8, 0, 128), U2(0.5, -24, 0, 40), "", "GothamBlack", "Center", (1, 0.85, 0.3)),
        button("WatchAd", U2(0.75, 0, 1, -78), U2(0, 200, 0, 50), "FREE (WATCH AD)", (0.55, 0.85, 1), anchor=(0.5, 1)),
        button("Open", U2(0.75, 0, 1, -16), U2(0, 180, 0, 56), "OPEN", (1, 0.77, 0), anchor=(0.5, 1)),
    ])])
capsule.pop("name")

# Duel (E7-2): a list of players to challenge (rows cloned from Template).
duel_row = node("Template", "Frame", {"Visible": False, "Size": U2(1, -12, 0, 60),
    "BackgroundColor3": [0.16, 0.18, 0.26]}, [corner(10),
    label("ItemName", U2(0, 14, 0, 6), U2(0.6, -14, 0, 28), "Player"),
    label("Detail", U2(0, 14, 0, 34), U2(0.6, -14, 0, 20), "Lv 1", "GothamMedium", color=(0.8, 0.85, 0.95)),
    button("Action", U2(1, -8, 0.5, 0), U2(0, 150, 0, 48), "CHALLENGE", (1, 0.55, 0.35), anchor=(1, 0.5))])
duel = node("Duel", "ScreenGui", {"Enabled": False, "ResetOnSpawn": False, "ZIndexBehavior": "Sibling", "DisplayOrder": 5},
    [panel("1v1 Duel", [scroller("List", node("Layout", "UIListLayout", {"Padding": UD(0, 8), "SortOrder": "LayoutOrder"})), duel_row])])
duel.pop("name")

# Duel invite popup and duel timer: always-enabled ScreenGui, children shown by the client.
invite = node("Invite", "Frame", {"Visible": False, "AnchorPoint": V2(0.5, 0), "Position": U2(0.5, 0, 0, 72),
    "Size": U2(0, 340, 0, 120), "BackgroundColor3": [0.12, 0.1, 0.18], "BackgroundTransparency": 0.05}, [corner(14),
    label("Text", U2(0, 12, 0, 8), U2(1, -24, 0, 44), "X challenges you to a duel!", "GothamBold", "Center"),
    button("Accept", U2(0.5, -8, 1, -10), U2(0, 150, 0, 52), "ACCEPT", (0.45, 0.9, 0.45), anchor=(1, 1)),
    button("Decline", U2(0.5, 8, 1, -10), U2(0, 150, 0, 52), "NO THANKS", (0.85, 0.85, 0.9), anchor=(0, 1))])
timer = label("Timer", U2(0.5, 0, 0, 66), U2(0, 300, 0, 34), "DUEL 1:30", "GothamBlack", "Center", (1, 0.6, 0.35),
    {"AnchorPoint": V2(0.5, 0), "Visible": False, "BackgroundTransparency": 0.3, "BackgroundColor3": [0.1, 0.08, 0.14]})
forfeit = button("Forfeit", U2(0.5, 0, 0, 104), U2(0, 140, 0, 46), "GIVE UP", (0.85, 0.85, 0.9), anchor=(0.5, 0))
forfeit["properties"]["Visible"] = False
duel_hud = node("DuelHud", "ScreenGui", {"Enabled": True, "ResetOnSpawn": False, "ZIndexBehavior": "Sibling", "DisplayOrder": 6},
    [invite, timer, forfeit])
duel_hud.pop("name")

# Decor (E6-2): rows with BUY and PLACE.
decor_row = node("Template", "Frame", {"Visible": False, "Size": U2(1, -12, 0, 64),
    "BackgroundColor3": [0.16, 0.18, 0.26]}, [corner(10),
    node("Swatch", "Frame", {"Position": U2(0, 8, 0.5, -22), "Size": U2(0, 44, 0, 44),
         "BackgroundColor3": [1, 1, 1]}, [corner(8)]),
    label("ItemName", U2(0, 64, 0, 6), U2(0.45, -64, 0, 28), "Item"),
    label("Detail", U2(0, 64, 0, 34), U2(0.45, -64, 0, 22), "Owned 0", "GothamMedium", color=(0.8, 0.85, 0.95)),
    button("Action", U2(1, -132, 0.5, 0), U2(0, 112, 0, 48), "BUY", (1, 0.77, 0), anchor=(1, 0.5)),
    button("Place", U2(1, -8, 0.5, 0), U2(0, 112, 0, 48), "PLACE", (0.55, 0.85, 1), anchor=(1, 0.5))])
decor = node("Decor", "ScreenGui", {"Enabled": False, "ResetOnSpawn": False, "ZIndexBehavior": "Sibling", "DisplayOrder": 5},
    [panel("Rooftop Decor", [scroller("List", node("Layout", "UIListLayout", {"Padding": UD(0, 8), "SortOrder": "LayoutOrder"})), decor_row])])
decor.pop("name")

# Decor edit bar: shown while editing the roof.
bar = node("Bar", "Frame", {"Visible": False, "AnchorPoint": V2(0.5, 1), "Position": U2(0.5, 0, 1, -12),
    "Size": U2(0, 470, 0, 112), "BackgroundColor3": [0.1, 0.12, 0.18], "BackgroundTransparency": 0.1}, [corner(14),
    label("Hint", U2(0, 12, 0, 6), U2(1, -24, 0, 34), "Tap your roof to place", "GothamBold", "Center"),
    button("Rotate", U2(0, 10, 1, -8), U2(0, 106, 0, 56), "ROTATE", (0.85, 0.85, 0.9), anchor=(0, 1)),
    button("Remove", U2(0, 124, 1, -8), U2(0, 106, 0, 56), "REMOVE", (1, 0.55, 0.45), anchor=(0, 1)),
    button("Show", U2(0, 238, 1, -8), U2(0, 106, 0, 56), "KITE", (0.55, 0.85, 1), anchor=(0, 1)),
    button("Done", U2(1, -10, 1, -8), U2(0, 106, 0, 56), "DONE", (0.45, 0.9, 0.45), anchor=(1, 1))])
decor_hud = node("DecorHud", "ScreenGui", {"Enabled": True, "ResetOnSpawn": False, "ZIndexBehavior": "Sibling", "DisplayOrder": 6}, [bar])
decor_hud.pop("name")

# E11-3 settings: four rows with an ON/OFF toggle each.
settings_rows = [node(f"Row{i}", "Frame", {"Position": U2(0, 12, 0, 84 + (i - 1) * 60), "Size": U2(1, -24, 0, 52),
    "BackgroundColor3": [0.16, 0.18, 0.26]}, [corner(10),
    label("Name", U2(0, 12, 0, 0), U2(1, -130, 1, 0), "Setting"),
    button("Toggle", U2(1, -8, 0.5, 0), U2(0, 100, 0, 44), "ON", (0.45, 0.9, 0.55), anchor=(1, 0.5))]) for i in (1, 2, 3, 4)]
settings = node("Settings", "ScreenGui", {"Enabled": False, "ResetOnSpawn": False, "ZIndexBehavior": "Sibling", "DisplayOrder": 5},
    [panel("Settings", settings_rows)])
settings.pop("name")

# E14-1 daily streak calendar: 7 tiles in one row; shown by src/client/Daily.client.luau when DailyPaid changes.
def day_tile(i):
    return node(f"Day{i}", "Frame", {"Position": U2((i - 1) / 7, 4, 0, 0), "Size": U2(1 / 7, -8, 1, 0),
        "BackgroundColor3": [0.16, 0.18, 0.26]}, [corner(10),
        node("Stroke", "UIStroke", {"Thickness": 3, "Color": [1, 0.8, 0.25], "Enabled": False}),
        label("DayName", U2(0, 4, 0, 6), U2(1, -8, 0.22, 0), "Day 1", align="Center"),
        label("Icon", U2(0, 4, 0.28, 0), U2(1, -8, 0.3, 0), "🪙", align="Center"),
        label("Reward", U2(0, 4, 0.62, 0), U2(1, -8, 0.16, 0), "50", align="Center", color=(1, 0.85, 0.4)),
        label("Check", U2(0, 4, 0.8, 0), U2(1, -8, 0.16, 0), "", align="Center", color=(0.45, 0.9, 0.55))])
daily_panel = panel("Daily streak", [
    node("Tiles", "Frame", {"Position": U2(0, 12, 0, 86), "Size": U2(1, -24, 0, 120), "BackgroundTransparency": 1},
         [day_tile(i) for i in range(1, 8)]),
    label("Hint", U2(0, 16, 0, 214), U2(1, -32, 0, 22), "Come back tomorrow to keep your streak!", "GothamMedium",
          align="Center", color=(0.8, 0.85, 0.95)),
    button("Collect", U2(0.5, 0, 0, 244), U2(0, 180, 0, 48), "Collect!", (0.45, 0.9, 0.55), anchor=(0.5, 0)),
])
# shorter than the menus (fits a 320 px tall phone): fixed height, width up to 640
daily_panel["properties"]["Size"] = U2(0.94, 0, 0, 304)
daily_panel["children"][1]["properties"]["MaxSize"] = V2(640, 304)
daily = node("Daily", "ScreenGui", {"Enabled": False, "ResetOnSpawn": False, "ZIndexBehavior": "Sibling", "DisplayOrder": 7},
    [daily_panel])
daily.pop("name")

# E14-2 achievements: a scrolling list of rows, filled by src/client/Awards.client.luau.
award_row = node("Template", "Frame", {"Visible": False, "Size": U2(1, -12, 0, 64),
    "BackgroundColor3": [0.16, 0.18, 0.26]}, [corner(10),
    label("Icon", U2(0, 8, 0.5, -20), U2(0, 40, 0, 40), "🏆", align="Center"),
    label("ItemName", U2(0, 56, 0, 6), U2(0.6, -56, 0, 24), "Achievement"),
    label("Detail", U2(0, 56, 0, 30), U2(0.6, -56, 0, 18), "Detail", "GothamMedium", color=(0.8, 0.85, 0.95)),
    node("Bar", "Frame", {"Position": U2(0, 56, 1, -12), "Size": U2(0.6, -56, 0, 6), "BorderSizePixel": 0,
         "BackgroundColor3": [0.3, 0.32, 0.4]}, [corner(3),
         node("Fill", "Frame", {"Size": U2(0, 0, 1, 0), "BorderSizePixel": 0, "BackgroundColor3": [1, 0.8, 0.25]}, [corner(3)])]),
    label("Reward", U2(1, -8, 0.5, 0), U2(0.36, -16, 0, 26), "+50", align="Right", color=(1, 0.85, 0.4),
          extra={"AnchorPoint": V2(1, 0.5)}),
    # E14-3: shown instead of Reward once unlocked
    button("Wear", U2(1, -8, 0.5, 0), U2(0, 100, 0, 44), "WEAR", (1, 0.77, 0), anchor=(1, 0.5))])
awards = node("Awards", "ScreenGui", {"Enabled": False, "ResetOnSpawn": False, "ZIndexBehavior": "Sibling", "DisplayOrder": 5},
    [panel("Achievements", [scroller("List", node("Layout", "UIListLayout", {"Padding": UD(0, 8), "SortOrder": "LayoutOrder"})), award_row])])
awards.pop("name")

# E7-3 gift picker: players to send the chosen kite to (rows cloned from Template by Gift.client).
gift_row = node("Template", "Frame", {"Visible": False, "Size": U2(1, -12, 0, 60),
    "BackgroundColor3": [0.16, 0.18, 0.26]}, [corner(10),
    label("ItemName", U2(0, 14, 0, 6), U2(0.6, -14, 0, 28), "Player"),
    label("Detail", U2(0, 14, 0, 34), U2(0.6, -14, 0, 20), "Lv 1", "GothamMedium", color=(0.8, 0.85, 0.95)),
    button("Action", U2(1, -8, 0.5, 0), U2(0, 120, 0, 48), "SEND", (1, 0.6, 0.75), anchor=(1, 0.5))])
gift = node("Gift", "ScreenGui", {"Enabled": False, "ResetOnSpawn": False, "ZIndexBehavior": "Sibling", "DisplayOrder": 6},
    [panel("Gift a kite", [scroller("List", node("Layout", "UIListLayout", {"Padding": UD(0, 8), "SortOrder": "LayoutOrder"})), gift_row])])
gift.pop("name")

# E14-6 Patang Pass: tier, progress bar, next reward and five tiles (filled by src/client/Pass.client.luau).
def pass_tile(i):
    return node(f"Tile{i}", "Frame", {"Position": U2((i - 1) / 5, 4, 0, 0), "Size": U2(1 / 5, -8, 1, 0),
        "BackgroundColor3": [0.16, 0.18, 0.26]}, [corner(10),
        label("Number", U2(0, 4, 0, 6), U2(1, -8, 0.3, 0), "1", align="Center"),
        label("Reward", U2(0, 4, 0.4, 0), U2(1, -8, 0.5, 0), "50", align="Center", color=(1, 0.85, 0.4))])
pass_panel = panel("Patang Pass", [
    label("Tier", U2(0, 16, 0, 86), U2(0.5, -16, 0, 28), "Tier 0 / 20", "GothamBlack"),
    label("Ends", U2(1, -16, 0, 90), U2(0.5, -16, 0, 22), "Ends in 28d", "GothamMedium", align="Right",
          color=(0.8, 0.85, 0.95), extra={"AnchorPoint": V2(1, 0)}),
    node("Bar", "Frame", {"Position": U2(0, 16, 0, 122), "Size": U2(1, -32, 0, 14), "BorderSizePixel": 0,
         "BackgroundColor3": [0.3, 0.32, 0.4]}, [corner(7),
         node("Fill", "Frame", {"Size": U2(0, 0, 1, 0), "BorderSizePixel": 0, "BackgroundColor3": [0.5, 0.8, 1]}, [corner(7)])]),
    label("Next", U2(0, 16, 0, 144), U2(1, -32, 0, 24), "Next: 50 coins", "GothamMedium", color=(1, 0.85, 0.4)),
    node("Tiles", "Frame", {"Position": U2(0, 12, 0, 178), "Size": U2(1, -24, 0, 100), "BackgroundTransparency": 1},
         [pass_tile(i) for i in range(1, 6)]),
])
pass_gui = node("Pass", "ScreenGui", {"Enabled": False, "ResetOnSpawn": False, "ZIndexBehavior": "Sibling", "DisplayOrder": 5},
    [pass_panel])
pass_gui.pop("name")

out = os.path.join(os.path.dirname(__file__), "..", "src", "gui")
for name, tree in (("Shop", shop), ("KiteBook", book), ("Capsule", capsule), ("Duel", duel), ("DuelHud", duel_hud),
                   ("Decor", decor), ("DecorHud", decor_hud), ("Settings", settings), ("Daily", daily), ("Awards", awards), ("Gift", gift), ("Pass", pass_gui)):
    with open(os.path.join(out, name + ".model.json"), "w") as f:
        json.dump(tree, f, indent=1)
print("wrote Shop, KiteBook, Capsule, Duel, DuelHud, Decor, DecorHud, Settings, Daily, Awards, Gift and Pass layouts")
