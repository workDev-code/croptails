#!/usr/bin/env python3
"""Build overview.png from the four rendered mock screenshots."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

BASE = Path(__file__).resolve().parent
W, H = 1600, 1000
BG = (17, 28, 31)
CREAM = (243, 229, 194)
MUTED = (168, 196, 184)
GOLD = (200, 167, 49)
YELLOW = (234, 225, 120)
DARK = (33, 48, 51)

canvas = Image.new("RGB", (W, H), BG)
draw = ImageDraw.Draw(canvas)
bold = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
regular = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
try:
    f_title = ImageFont.truetype(bold, 30)
    f_sub = ImageFont.truetype(regular, 14)
    f_cap = ImageFont.truetype(bold, 14)
    f_note = ImageFont.truetype(regular, 12)
except OSError:
    f_title = f_sub = f_cap = f_note = ImageFont.load_default()

draw.rectangle((0, 0, W, 68), fill=(27, 43, 46))
draw.rectangle((0, 68, W, 70), fill=(72, 102, 101))
draw.text((24, 14), "CHICKEN NPC - FEATURE MOCK", font=f_title, fill=CREAM)
draw.text(
    (25, 49),
    "Preview-only proposals: fake data, existing art assets, no gameplay wiring. Open the interactive scene to try each page.",
    font=f_sub,
    fill=MUTED,
)
badge = "NOT IMPLEMENTED"
bw = int(draw.textlength(badge, font=f_cap))
draw.rounded_rectangle((W - 24 - bw - 24, 20, W - 24, 48), radius=4, fill=YELLOW)
draw.text((W - 24 - bw - 12, 26), badge, font=f_cap, fill=DARK)

items = [
    ("01_needs_condition.png", "01  NEEDS & CONDITION", "satisfaction bars + derived condition + time decay"),
    ("02_care_interaction.png", "02  CARE INTERACTION", "Feed / Brush / Rest / Pet with visible feedback"),
    ("03_friendship_personality.png", "03  FRIENDSHIP & PERSONALITY", "bond tiers, lay bonus, personality notes"),
    ("04_production_nest.png", "04  PRODUCTION & NEST", "lay timer, nest capacity, ready-hold, collection"),
]
margin, gap, top, cap_h = 16, 16, 84, 25
img_w = (W - margin * 2 - gap) // 2
img_h = round(img_w * 9 / 16)
row_h = cap_h + img_h + gap
for i, (filename, title, subtitle) in enumerate(items):
    col, row = i % 2, i // 2
    x = margin + col * (img_w + gap)
    y = top + row * row_h
    draw.text((x, y + 1), title, font=f_cap, fill=YELLOW)
    tw = draw.textlength(title, font=f_cap)
    draw.text((x + tw + 12, y + 3), subtitle, font=f_note, fill=MUTED)
    image = Image.open(BASE / filename).convert("RGB").resize((img_w, img_h), Image.Resampling.LANCZOS)
    canvas.paste(image, (x, y + cap_h))
    draw.rectangle((x - 1, y + cap_h - 1, x + img_w, y + cap_h + img_h), outline=GOLD, width=1)
canvas.save(BASE / "overview.png")
print("saved", BASE / "overview.png", canvas.size)
