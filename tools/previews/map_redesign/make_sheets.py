#!/usr/bin/env python3
"""Compose annotated overview and before/after comparison sheets from the raw preview renders."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parents[2] / "docs" / "previews" / "map_redesign"
FONT_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FONT_REG = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"

CREAM = (250, 244, 222)
DARK = (28, 43, 34)
PILL = (30, 48, 38, 226)
BORDER = (248, 239, 211, 235)


def font(size, bold=True):
    return ImageFont.truetype(FONT_BOLD if bold else FONT_REG, size)


def badge(draw, xy, text, fnt, pad=(16, 10), fill=PILL, outline=BORDER, text_fill=CREAM):
    x, y = xy
    box = draw.textbbox((0, 0), text, font=fnt)
    w = box[2] - box[0] + pad[0] * 2
    h = box[3] - box[1] + pad[1] * 2
    rect = (x, y, x + w, y + h)
    draw.rounded_rectangle(rect, radius=h // 2, fill=fill, outline=outline, width=2)
    draw.text((x + pad[0] - box[0], y + pad[1] - box[1]), text, font=fnt, fill=text_fill)
    return rect


def leader(draw, pts, dot=True):
    if len(pts) < 2:
        return
    draw.line(pts, fill=(26, 42, 33, 210), width=5, joint="curve")
    draw.line(pts, fill=(250, 242, 213, 240), width=2, joint="curve")
    if dot:
        x, y = pts[-1]
        draw.ellipse((x - 6, y - 6, x + 6, y + 6), fill=(26, 42, 33, 230))
        draw.ellipse((x - 4, y - 4, x + 4, y + 4), fill=(250, 242, 213, 255))


def annotate_overview():
    base = Image.open(HERE / "map_overview.png").convert("RGBA")
    overlay = Image.new("RGBA", base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    # Screen mapping for the 1600x1000 overview: s = (world - (352,224)) * 2 + (800,500).
    d.text((80, 46), "ĐỀ XUẤT BỐ CỤC MAP MỚI", font=font(42), fill=CREAM, stroke_width=4, stroke_fill=DARK)
    d.text((82, 104), "Tổng quan đảo · mockup dựng từ asset hiện có · chưa implement vào game",
           font=font(20, False), fill=(226, 236, 208), stroke_width=2, stroke_fill=(26, 42, 33))

    r1 = badge(d, (62, 300), "NHÀ Ở", font(24))
    leader(d, [(r1[2], (r1[1] + r1[3]) // 2), (330, (r1[1] + r1[3]) // 2), (438, 372)])
    r2 = badge(d, (1388, 306), "NÔNG TRẠI", font(24))
    leader(d, [(r2[0], (r2[1] + r2[3]) // 2), (1290, (r2[1] + r2[3]) // 2), (1212, 430)])
    r3 = badge(d, (1280, 690), "SÂN GÀ + CHUỒNG", font(24))
    leader(d, [(r3[0], (r3[1] + r3[3]) // 2), (1090, (r3[1] + r3[3]) // 2), (964, 706)])
    r4 = badge(d, (62, 668), "HỒ NƯỚC", font(24))
    leader(d, [(r4[2], (r4[1] + r4[3]) // 2), (350, (r4[1] + r4[3]) // 2), (444, 678)])

    lx, ly, lw, lh = 1048, 836, 520, 142
    d.rounded_rectangle((lx, ly, lx + lw, ly + lh), radius=18, fill=(26, 42, 34, 218), outline=BORDER, width=2)
    d.text((lx + 22, ly + 14), "ĐIỂM CHÍNH", font=font(20), fill=(240, 225, 170))
    lines = [
        "• Đảo hữu cơ, nước bao quanh liền mạch",
        "• Đường mòn nối nhà → nông trại → sân gà",
        "• 20 cây (3 mẫu trọn vẹn: nhỏ, lớn, hoa tím) + hoa, cỏ, đá",
        "• Hồ nước và biển xuất hiện ngay từ frame spawn",
    ]
    for i, line in enumerate(lines):
        d.text((lx + 22, ly + 44 + i * 23), line, font=font(16, False), fill=CREAM)

    d.text((80, 932), "Lưới 44×28 tile · camera spawn hiển thị 20×11 tile",
           font=font(16, False), fill=(218, 230, 202), stroke_width=2, stroke_fill=(26, 42, 33))

    out = Image.alpha_composite(base, overlay).convert("RGB")
    out.save(HERE / "map_overview_annotated.png")


def compare(old_name, new_name, out_name, title, left_label, right_label, panel_w):
    old = Image.open(HERE / old_name).convert("RGB")
    new = Image.open(HERE / new_name).convert("RGB")
    ph = round(panel_w * old.height / old.width)
    old_r = old.resize((panel_w, ph), Image.LANCZOS)
    new_r = new.resize((panel_w, ph), Image.LANCZOS)
    margin = 26
    gap = 26
    header = 92
    canvas_w = margin * 2 + panel_w * 2 + gap
    canvas_h = header + ph + margin
    canvas = Image.new("RGB", (canvas_w, canvas_h), (26, 38, 32))
    d = ImageDraw.Draw(canvas)
    d.text((margin, 20), title, font=font(34), fill=CREAM)
    canvas.paste(old_r, (margin, header))
    canvas.paste(new_r, (margin + panel_w + gap, header))
    d.rectangle((margin - 2, header - 2, margin + panel_w + 1, header + ph + 1), outline=(100, 118, 104), width=2)
    x2 = margin + panel_w + gap
    d.rectangle((x2 - 2, header - 2, x2 + panel_w + 1, header + ph + 1), outline=(176, 205, 150), width=3)
    badge(d, (margin + 14, header + 14), left_label, font(22), fill=(72, 40, 38, 230), outline=(245, 205, 190, 235))
    badge(d, (x2 + 14, header + 14), right_label, font(22), fill=(32, 66, 47, 232), outline=(216, 238, 191, 235))
    canvas.save(HERE / out_name)


def main():
    annotate_overview()
    compare("old_overview.png", "map_overview.png", "compare_overview.png",
            "TỔNG QUAN MAP: HIỆN TẠI vs ĐỀ XUẤT", "HIỆN TẠI", "ĐỀ XUẤT", 940)
    compare("old_spawn_view.png", "map_spawn_view.png", "compare_spawn.png",
            "FRAME SPAWN (CAMERA 2×): HIỆN TẠI vs ĐỀ XUẤT", "HIỆN TẠI", "ĐỀ XUẤT", 940)
    print("sheets saved")


if __name__ == "__main__":
    main()
