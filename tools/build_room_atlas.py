#!/usr/bin/env python3
"""Generate stylized 16-room interior atlas and 12-piece furniture cutout sheet for Effect 11."""

import pathlib
from PIL import Image, ImageDraw

OUT_DIR = pathlib.Path("assets/textures/rooms")
OUT_DIR.mkdir(parents=True, exist_ok=True)


def draw_room_tile(idx: int, pal: dict) -> Image.Image:
    sz = 256
    im = Image.new("RGB", (sz, sz), pal["wall"])
    d = ImageDraw.Draw(im)

    # Perspective-unwrapped room:
    # Center [64..192, 64..192] = back wall
    # Left [0..64], Right [192..256] = side walls
    # Top [0..64] = ceiling, Bottom [192..256] = floor
    d.polygon([(0, 0), (sz, 0), (192, 64), (64, 64)], fill=pal["ceil"])
    d.polygon([(0, sz), (sz, sz), (192, 192), (64, 192)], fill=pal["floor"])
    d.polygon([(0, 0), (64, 64), (64, 192), (0, sz)], fill=pal["side"])
    d.polygon([(sz, 0), (sz, sz), (192, 192), (192, 64)], fill=pal["side"])
    d.rectangle([64, 64, 192, 192], fill=pal["wall"])

    # Corner creases and baseboards
    d.line([(0, 0), (64, 64)], fill=pal["trim"], width=2)
    d.line([(sz, 0), (192, 64)], fill=pal["trim"], width=2)
    d.line([(0, sz), (64, 192)], fill=pal["trim"], width=2)
    d.line([(sz, sz), (192, 192)], fill=pal["trim"], width=2)
    d.rectangle([64, 182, 192, 192], fill=pal["trim"])

    # Ceiling light fixture
    d.ellipse([114, 20, 142, 38], fill=pal["lamp"])

    # Floor rug or planks
    for x in range(16, 240, 28):
        d.line([(x, 192), (x + (x - 128) // 2, 256)], fill=pal["trim"], width=1)
    if idx % 3 != 2:
        d.polygon([(82, 202), (174, 202), (198, 244), (58, 244)], fill=pal["accent"])

    # Back-wall stylized details per room type
    if idx in (0, 2, 7, 10, 13):  # Living / Dining / Lodge / Lounge
        d.rectangle([86, 84, 130, 118], fill=pal["accent"], outline=pal["trim"], width=3)
        d.rectangle([140, 90, 174, 122], fill=pal["prop"], outline=pal["trim"], width=2)
        d.rectangle([76, 138, 180, 182], fill=pal["prop"])
    elif idx in (1, 15):  # Bedroom / Attic
        d.rectangle([84, 122, 172, 182], fill=pal["accent"])
        d.rectangle([90, 126, 126, 144], fill=(242, 242, 246))
        d.rectangle([130, 126, 166, 144], fill=(242, 242, 246))
        d.ellipse([114, 78, 142, 106], fill=pal["lamp"], outline=pal["trim"], width=2)
    elif idx in (3, 8, 9, 11):  # Office / Warehouse Office / Library / Studio
        for sy in (84, 108, 132):
            d.rectangle([76, sy, 180, sy + 6], fill=pal["trim"])
            for bx in range(80, 176, 14):
                d.rectangle([bx, sy - 12, bx + 9, sy], fill=pal["accent"] if (bx + sy) % 2 == 0 else pal["prop"])
        d.rectangle([82, 152, 174, 182], fill=pal["prop"])
    else:  # Shop / Cafe / Workshop / Kitchen / Bakery / Garage
        d.rectangle([74, 80, 182, 132], fill=pal["side"], outline=pal["trim"], width=2)
        for bx in range(82, 176, 22):
            d.rectangle([bx, 94, bx + 14, 124], fill=pal["accent"])
        d.rectangle([74, 144, 182, 182], fill=pal["prop"])

    return im


def build_room_atlas() -> None:
    palettes = [
        {"wall": (232, 214, 184), "side": (204, 184, 152), "ceil": (244, 238, 224), "floor": (146, 104, 68), "trim": (96, 68, 44), "accent": (204, 86, 68), "prop": (118, 86, 62), "lamp": (255, 242, 178)},
        {"wall": (210, 222, 234), "side": (182, 196, 210), "ceil": (240, 244, 248), "floor": (156, 118, 82), "trim": (92, 98, 112), "accent": (84, 138, 186), "prop": (124, 96, 72), "lamp": (255, 238, 170)},
        {"wall": (236, 228, 206), "side": (210, 200, 176), "ceil": (246, 244, 238), "floor": (182, 176, 166), "trim": (108, 96, 84), "accent": (88, 164, 122), "prop": (214, 206, 194), "lamp": (255, 246, 196)},
        {"wall": (218, 228, 236), "side": (188, 200, 212), "ceil": (240, 245, 250), "floor": (108, 118, 132), "trim": (72, 82, 96), "accent": (66, 146, 204), "prop": (142, 152, 164), "lamp": (222, 244, 255)},
        {"wall": (244, 218, 186), "side": (218, 188, 154), "ceil": (248, 240, 226), "floor": (176, 132, 92), "trim": (118, 76, 48), "accent": (228, 98, 72), "prop": (188, 138, 88), "lamp": (255, 232, 158)},
        {"wall": (224, 198, 172), "side": (194, 168, 142), "ceil": (242, 232, 218), "floor": (132, 88, 56), "trim": (86, 56, 36), "accent": (196, 112, 54), "prop": (112, 74, 48), "lamp": (255, 224, 146)},
        {"wall": (198, 202, 206), "side": (168, 172, 178), "ceil": (224, 228, 232), "floor": (116, 120, 126), "trim": (76, 80, 86), "accent": (226, 146, 48), "prop": (134, 98, 66), "lamp": (255, 236, 180)},
        {"wall": (192, 142, 96), "side": (164, 116, 76), "ceil": (214, 174, 132), "floor": (122, 82, 48), "trim": (82, 52, 30), "accent": (186, 68, 54), "prop": (104, 68, 42), "lamp": (255, 220, 138)},
        {"wall": (188, 196, 204), "side": (158, 166, 176), "ceil": (216, 222, 228), "floor": (98, 104, 112), "trim": (64, 70, 78), "accent": (236, 132, 44), "prop": (124, 130, 138), "lamp": (224, 240, 255)},
        {"wall": (208, 184, 152), "side": (182, 156, 126), "ceil": (238, 228, 210), "floor": (134, 94, 58), "trim": (88, 58, 36), "accent": (64, 128, 96), "prop": (114, 78, 48), "lamp": (255, 234, 164)},
        {"wall": (236, 218, 194), "side": (210, 190, 164), "ceil": (246, 240, 230), "floor": (152, 110, 74), "trim": (98, 70, 46), "accent": (176, 82, 88), "prop": (128, 92, 64), "lamp": (255, 238, 174)},
        {"wall": (226, 226, 232), "side": (198, 198, 208), "ceil": (244, 244, 248), "floor": (138, 134, 128), "trim": (84, 86, 94), "accent": (146, 98, 196), "prop": (118, 116, 124), "lamp": (242, 246, 255)},
        {"wall": (246, 228, 202), "side": (222, 200, 172), "ceil": (250, 244, 234), "floor": (178, 138, 98), "trim": (122, 84, 54), "accent": (224, 124, 86), "prop": (164, 118, 78), "lamp": (255, 236, 168)},
        {"wall": (214, 196, 184), "side": (186, 168, 156), "ceil": (238, 230, 224), "floor": (128, 92, 72), "trim": (84, 58, 46), "accent": (74, 144, 158), "prop": (106, 82, 72), "lamp": (255, 228, 158)},
        {"wall": (186, 192, 198), "side": (156, 162, 170), "ceil": (212, 218, 224), "floor": (96, 102, 108), "trim": (62, 66, 72), "accent": (216, 78, 56), "prop": (118, 122, 128), "lamp": (232, 242, 252)},
        {"wall": (222, 194, 156), "side": (194, 166, 130), "ceil": (236, 218, 192), "floor": (140, 100, 64), "trim": (94, 64, 38), "accent": (188, 116, 62), "prop": (120, 84, 52), "lamp": (255, 230, 152)},
    ]
    atlas = Image.new("RGB", (1024, 1024))
    for i in range(16):
        tile = draw_room_tile(i, palettes[i])
        tx = (i % 4) * 256
        ty = (i // 4) * 256
        atlas.paste(tile, (tx, ty))
    out_path = OUT_DIR / "room_atlas.png"
    atlas.save(out_path, format="PNG", optimize=True)
    print(f"Saved {out_path} ({out_path.stat().st_size // 1024} KB)")


def draw_furniture_tile(idx: int) -> Image.Image:
    sz = 256
    im = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    if idx == 0:  # Sofa (distinctive bright red/coral couch with cushions & armrests)
        d.rounded_rectangle([24, 116, 232, 204], radius=16, fill=(196, 66, 54, 255), outline=(92, 28, 22, 255), width=4)
        d.rounded_rectangle([40, 104, 216, 158], radius=12, fill=(216, 84, 68, 255), outline=(92, 28, 22, 255), width=3)
        d.rounded_rectangle([20, 134, 52, 206], radius=10, fill=(172, 54, 44, 255), outline=(92, 28, 22, 255), width=3)
        d.rounded_rectangle([204, 134, 236, 206], radius=10, fill=(172, 54, 44, 255), outline=(92, 28, 22, 255), width=3)
        d.rectangle([42, 206, 58, 226], fill=(78, 52, 34, 255))
        d.rectangle([198, 206, 214, 226], fill=(78, 52, 34, 255))
    elif idx == 1:  # Desk with monitor & chair silhouette (distinctive office desk)
        d.rectangle([28, 146, 228, 166], fill=(168, 118, 72, 255), outline=(78, 52, 30, 255), width=3)
        d.rectangle([38, 166, 56, 226], fill=(112, 78, 48, 255), outline=(64, 44, 26, 255), width=2)
        d.rectangle([198, 166, 218, 226], fill=(112, 78, 48, 255), outline=(64, 44, 26, 255), width=2)
        d.rectangle([88, 86, 168, 134], fill=(42, 54, 68, 255), outline=(24, 30, 38, 255), width=3)
        d.rectangle([96, 94, 160, 126], fill=(132, 204, 238, 255))
        d.rectangle([122, 134, 134, 146], fill=(56, 62, 70, 255))
    elif idx == 2:  # Floor lamp
        d.polygon([(92, 92), (164, 92), (146, 44), (110, 44)], fill=(252, 218, 124, 255), outline=(112, 82, 34, 255), width=3)
        d.rectangle([124, 92, 132, 216], fill=(82, 76, 68, 255))
        d.ellipse([98, 210, 158, 226], fill=(74, 70, 64, 255))
    elif idx == 3:  # Potted plant
        d.polygon([(92, 162), (164, 162), (150, 224), (106, 224)], fill=(186, 92, 56, 255), outline=(92, 44, 26, 255), width=3)
        d.ellipse([74, 78, 138, 156], fill=(64, 156, 72, 255))
        d.ellipse([116, 68, 182, 152], fill=(82, 178, 84, 255))
        d.ellipse([96, 46, 160, 132], fill=(96, 196, 96, 255))
    elif idx == 4:  # Table
        d.rectangle([38, 146, 218, 164], fill=(178, 124, 76, 255), outline=(86, 56, 32, 255), width=3)
        d.rectangle([50, 164, 66, 224], fill=(124, 84, 48, 255))
        d.rectangle([190, 164, 206, 224], fill=(124, 84, 48, 255))
    elif idx == 5:  # Bed
        d.rectangle([28, 124, 44, 224], fill=(116, 76, 44, 255))
        d.rectangle([44, 148, 222, 214], fill=(84, 142, 196, 255), outline=(44, 76, 108, 255), width=3)
        d.rounded_rectangle([48, 132, 92, 154], radius=6, fill=(242, 242, 248, 255))
        d.rectangle([210, 158, 226, 224], fill=(116, 76, 44, 255))
    elif idx == 6:  # Bookshelf
        d.rectangle([54, 46, 202, 224], fill=(134, 88, 52, 255), outline=(72, 46, 26, 255), width=4)
        for sy in (86, 130, 174):
            d.rectangle([62, sy, 194, sy + 8], fill=(96, 62, 34, 255))
            for bx in range(68, 186, 16):
                d.rectangle([bx, sy - 26, bx + 11, sy], fill=(196, 76, 64, 255) if (bx + sy) % 3 == 0 else (68, 144, 196, 255))
    elif idx == 7:  # Shop counter
        d.rectangle([30, 134, 226, 224], fill=(184, 142, 96, 255), outline=(88, 62, 38, 255), width=3)
        d.rectangle([24, 124, 232, 138], fill=(224, 212, 192, 255))
    elif idx == 8:  # Armchair
        d.rounded_rectangle([58, 112, 198, 206], radius=14, fill=(68, 146, 132, 255), outline=(34, 78, 70, 255), width=3)
        d.rectangle([68, 206, 82, 226], fill=(74, 52, 36, 255))
        d.rectangle([174, 206, 188, 226], fill=(74, 52, 36, 255))
    elif idx == 9:  # Workbench
        d.rectangle([32, 142, 224, 158], fill=(166, 120, 76, 255), outline=(74, 52, 34, 255), width=3)
        d.rectangle([44, 158, 62, 224], fill=(84, 90, 98, 255))
        d.rectangle([194, 158, 212, 224], fill=(84, 90, 98, 255))
        d.rectangle([140, 120, 186, 142], fill=(216, 78, 56, 255))
    elif idx == 10:  # Crate stack
        d.rectangle([48, 144, 136, 224], fill=(168, 118, 66, 255), outline=(82, 54, 28, 255), width=3)
        d.rectangle([128, 148, 208, 224], fill=(152, 104, 56, 255), outline=(76, 50, 26, 255), width=3)
        d.rectangle([82, 74, 166, 148], fill=(182, 132, 74, 255), outline=(88, 58, 30, 255), width=3)
    else:  # Cafe coffee machine & cups
        d.rectangle([72, 118, 184, 224], fill=(78, 84, 94, 255), outline=(42, 46, 52, 255), width=3)
        d.rectangle([92, 152, 164, 194], fill=(42, 46, 52, 255))
        d.rectangle([108, 166, 128, 192], fill=(238, 232, 220, 255))

    return im


def build_furniture_sheet() -> None:
    sheet = Image.new("RGBA", (1024, 768), (0, 0, 0, 0))
    for i in range(12):
        tile = draw_furniture_tile(i)
        tx = (i % 4) * 256
        ty = (i // 4) * 256
        sheet.paste(tile, (tx, ty))
    out_path = OUT_DIR / "furniture_sheet.png"
    sheet.save(out_path, format="PNG", optimize=True)
    print(f"Saved {out_path} ({out_path.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    build_room_atlas()
    build_furniture_sheet()
