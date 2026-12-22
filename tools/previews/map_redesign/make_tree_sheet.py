from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
H = Path(__file__).resolve().parents[2] / "docs" / "previews" / "map_redesign"
src = Image.open(H.parents[2] / "assets/game/objects/basic_grass_biom_things.png").convert("RGBA")
FB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FR = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
BG, CARD, GRASS, CREAM = (26, 38, 32), (36, 54, 44), (192, 212, 112), (250, 244, 222)
items = [((0, 0, 16, 32), "Cây nhỏ", "14×28 px · vùng 16×32"),
         ((19, 0, 45, 32), "Cây lớn", "24×30 px · vùng 26×32"),
         ((51, 0, 77, 32), "Cây hoa tím", "24×30 px · vùng 26×32")]
canvas = Image.new("RGB", (802, 452), BG)
d = ImageDraw.Draw(canvas)
d.text((22, 18), "3 SPRITE CÂY TRỌN VẸN ĐƯỢC DÙNG TRONG MOCKUP", font=ImageFont.truetype(FB, 24), fill=CREAM)
for i, (box, name, sub) in enumerate(items):
    x0, y0 = 22 + i * 266, 68
    d.rounded_rectangle((x0, y0, x0 + 250, y0 + 362), radius=16, fill=CARD, outline=(110, 138, 112), width=2)
    crop = src.crop(box)
    big = crop.resize((crop.width * 6, crop.height * 6), Image.NEAREST)
    canvas.paste(Image.new("RGB", (214, 210), GRASS), (x0 + 18, y0 + 24))
    canvas.paste(big, (x0 + (250 - big.width) // 2, y0 + 234 - big.height), big)
    d.text((x0 + 18, y0 + 252), name, font=ImageFont.truetype(FB, 20), fill=CREAM)
    d.text((x0 + 18, y0 + 282), sub, font=ImageFont.truetype(FR, 14), fill=(196, 214, 184))
canvas.save(H / "tree_sprites_used.png")
print("tree sheet saved")
