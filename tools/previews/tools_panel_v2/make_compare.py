"""Stacks v1 (top) and v2 (bottom) preview crops, scaled 5x with nearest-neighbour.

Run after render_v2.gd: python3 tools/previews/tools_panel_v2/make_compare.py
"""
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parents[2] / "docs" / "previews" / "tools_panel_v2"
SCALE = 5
W, H = 162, 36

v1 = Image.open(HERE / "v1_full.png").convert("RGB").crop((0, 0, W, H))
v2 = Image.open(HERE / "v2_full.png").convert("RGB").crop((0, 0, W, H))

out = Image.new("RGB", (W * SCALE, H * SCALE * 2 + 10), (40, 40, 40))
out.paste(v1.resize((W * SCALE, H * SCALE), Image.NEAREST), (0, 0))
out.paste(v2.resize((W * SCALE, H * SCALE), Image.NEAREST), (0, H * SCALE + 10))
out.save(HERE / "compare_x5.png")
print(HERE / "compare_x5.png")
