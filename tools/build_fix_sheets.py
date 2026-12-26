#!/usr/bin/env python3
"""Generate fix_a..fix_e contact sheets, proof images, OFF check, and preset perf table."""

import pathlib
import subprocess
import numpy as np
from PIL import Image, ImageDraw

OUT_DIR = pathlib.Path("screenshots/fx_fix_sheets")
TMP_DIR = OUT_DIR / ".tmp"
OUT_DIR.mkdir(parents=True, exist_ok=True)
TMP_DIR.mkdir(parents=True, exist_ok=True)


def run_look(out_path: pathlib.Path, view: str, fx: str, preset: str = "high", t_val: float | None = None) -> str:
    cmd = ["./tools/look.sh", str(out_path), view, f"--fx={fx}", f"--preset={preset}"]
    if t_val is not None:
        cmd.append(f"--t={t_val:.2f}")
    res = subprocess.run(cmd, capture_output=True, text=True, check=True)
    return res.stdout + "\n" + res.stderr


def make_sheet(pairs: list[tuple[str, pathlib.Path]], title: str, out_path: pathlib.Path, cols: int = 2) -> None:
    tw, th = 420, 236
    pad, hdr, lbl = 10, 32, 24
    rows = (len(pairs) + cols - 1) // cols
    w = cols * tw + (cols + 1) * pad
    h = hdr + rows * (th + lbl) + (rows + 1) * pad
    canvas = Image.new("RGB", (w, h), (18, 22, 28))
    draw = ImageDraw.Draw(canvas)
    draw.text((pad, 8), title, fill=(240, 210, 120))
    for i, (caption, img_path) in enumerate(pairs):
        r = i // cols
        c = i % cols
        x = pad + c * (tw + pad)
        y = hdr + pad + r * (th + lbl + pad)
        im = Image.open(img_path).convert("RGB").resize((tw, th), Image.Resampling.LANCZOS)
        canvas.paste(im, (x, y))
        draw.text((x, y + th + 4), caption, fill=(210, 220, 230))
    canvas.save(out_path, format="PNG", optimize=True)
    print(f"Wrote {out_path} ({w}x{h})")


def main() -> None:
    # 1. fix_a: Effects 3 & 4 on all three tracks
    pairs_a = []
    for v in ("meadow_valley", "frost_pass", "ember_yard"):
        p_off = TMP_DIR / f"a3_{v}_off.png"
        p_on = TMP_DIR / f"a3_{v}_on.png"
        run_look(p_off, v, "1,2")
        run_look(p_on, v, "1,2,3")
        pairs_a.extend([(f"FX3 {v} (1,2)", p_off), (f"FX3 {v} (1,2,3)", p_on)])
    for v in ("meadow_valley", "frost_pass", "ember_harbor"):
        p_off = TMP_DIR / f"a4_{v}_off.png"
        p_on = TMP_DIR / f"a4_{v}_on.png"
        run_look(p_off, v, "1,2,3")
        run_look(p_on, v, "1,2,3,4")
        pairs_a.extend([(f"FX4 {v} (1..3)", p_off), (f"FX4 {v} (1..4)", p_on)])
    make_sheet(pairs_a, "Fix A: Effects 3 & 4 (All Three Tracks)", OUT_DIR / "fix_a.png", cols=2)

    # 2. fix_b: Effects 5, 1, 2
    pairs_b = []
    for v in ("car_close", "car_drift", "car_side"):
        p_off = TMP_DIR / f"b5_{v}_off.png"
        p_on = TMP_DIR / f"b5_{v}_on.png"
        run_look(p_off, v, "1,2,3,4")
        run_look(p_on, v, "1,2,3,4,5")
        pairs_b.extend([(f"FX5 {v} (1..4)", p_off), (f"FX5 {v} (1..5)", p_on)])
    for v in ("meadow_valley", "frost_pass"):
        p0 = TMP_DIR / f"b1_{v}_off.png"
        p1 = TMP_DIR / f"b1_{v}_on.png"
        p2 = TMP_DIR / f"b2_{v}_on.png"
        run_look(p0, v, "")
        run_look(p1, v, "1")
        run_look(p2, v, "1,2")
        pairs_b.extend([(f"FX1 {v} (OFF)", p0), (f"FX1 {v} (ON)", p1), (f"FX2 {v} (1,2)", p2), (f"FX2 {v} (1)", p1)])
    make_sheet(pairs_b, "Fix B: Effects 5 (IBL/PBR) & 1, 2 (Erosion & Far Ridges)", OUT_DIR / "fix_b.png", cols=2)

    # 3. fix_c: Effects 6, 8, 9 with spray
    pairs_c = []
    for v in ("meadow_ridge", "frost_tunnel", "ember_yard"):
        p_off = TMP_DIR / f"c6_{v}_off.png"
        p_on = TMP_DIR / f"c6_{v}_on.png"
        run_look(p_off, v, "1,2,3,4,5")
        run_look(p_on, v, "1,2,3,4,5,6")
        pairs_c.extend([(f"FX6 {v} (1..5)", p_off), (f"FX6 {v} (1..6)", p_on)])
    p8_off = TMP_DIR / "c8_off.png"
    p8_on = TMP_DIR / "c8_on.png"
    run_look(p8_off, "car_boost", "1,2,3,4,5,6,7")
    run_look(p8_on, "car_boost", "1,2,3,4,5,6,7,8")
    pairs_c.extend([("FX8 car_boost (1..7)", p8_off), ("FX8 car_boost (1..8)", p8_on)])

    p9_ms = OUT_DIR / "fx9_spray_meadow.png"
    p9_es = OUT_DIR / "fx9_spray_ember.png"
    p9_vc = TMP_DIR / "c9_vapor.png"
    run_look(p9_ms, "meadow_spray", "1,2,3,4,5,6,7,8,9")
    run_look(p9_es, "ember_spray", "1,2,3,4,5,6,7,8,9")
    run_look(p9_vc, "car_boost", "1,2,3,4,5,6,7,8,9", t_val=0.18)
    make_sheet([("Meadow River Spray", p9_ms), ("Ember Harbor Spray", p9_es)], "FX9 Shallow-Water Spray Walls", OUT_DIR / "fx9_spray.png", cols=2)
    pairs_c.extend([("FX9 Meadow Spray", p9_ms), ("FX9 Ember Spray", p9_es), ("FX9 Vapor Cone", p9_vc), ("FX9 Vapor Off (1..8)", p8_on)])
    make_sheet(pairs_c, "Fix C: Effects 6, 8 & 9 (Shafts, Afterburner, Vapor & Spray)", OUT_DIR / "fix_c.png", cols=2)

    # 4. fix_d: Effects 10 & 11 together
    pairs_d = []
    for v, tag in (("meadow_village", "fx10_11_meadow.png"), ("ember_yard", "fx10_11_ember.png"), ("frost_pass", "fx10_11_frost.png")):
        p_off = TMP_DIR / f"d_{v}_off.png"
        p_on = OUT_DIR / tag
        run_look(p_off, v, "1,2,3,4,5,6,7,8,9")
        run_look(p_on, v, "1,2,3,4,5,6,7,8,9,10,11")
        pairs_d.extend([(f"FX10+11 {v} (1..9)", p_off), (f"FX10+11 {v} (1..11)", p_on)])
    rooms_p = OUT_DIR / "rooms.png"
    run_look(rooms_p, "ember_yard", "1,2,3,4,5,6,7,8,9,10,11", t_val=0.5)
    pairs_d.extend([("Rooms Close (Ember)", rooms_p), ("Meadow Village Close", OUT_DIR / "fx10_11_meadow.png")])
    make_sheet(pairs_d, "Fix D: Effects 10 & 11 Together (Settlements + Interior Windows)", OUT_DIR / "fix_d.png", cols=2)

    # 5. fix_e & fx12_strip: 8 frames every 0.1s at jump_meadow + ember_pier + frost_jump
    strip_pairs = []
    for idx in range(8):
        tv = 0.1 * float(idx + 1)
        fp = TMP_DIR / f"strip_{idx}.png"
        run_look(fp, "jump_meadow", "1,2,3,4,5,6,7,8,9,10,11,12", t_val=tv)
        strip_pairs.append((f"t={tv:.1f}s", fp))
    make_sheet(strip_pairs, "FX12 Big-Air Trick Strip (jump_meadow, all FX ON)", OUT_DIR / "fx12_strip.png", cols=4)

    ep_p = TMP_DIR / "e_ember_pier.png"
    fj_p = TMP_DIR / "e_frost_jump.png"
    run_look(ep_p, "ember_pier", "1,2,3,4,5,6,7,8,9,10,11,12")
    run_look(fj_p, "frost_jump", "1,2,3,4,5,6,7,8,9,10,11,12")
    make_sheet(strip_pairs + [("ember_pier (1..12)", ep_p), ("frost_jump (1..12)", fj_p)], "Fix E: Effect 12 Big-Air Trick Strip & Jumps", OUT_DIR / "fix_e.png", cols=2)

    # 6. OFF CHECK across all 14 baseline views
    base_views = [
        "meadow_valley", "meadow_ridge", "meadow_river", "meadow_village",
        "frost_pass", "frost_tunnel", "frost_lake",
        "ember_harbor", "ember_yard", "ember_pier",
        "car_close", "car_drift", "car_boost", "jump_meadow",
    ]
    print("--- OFF CHECK (14 views) ---")
    for v in base_views:
        bp = pathlib.Path(f"screenshots/fx_base/{v}.png")
        fp = TMP_DIR / f"off_{v}.png"
        run_look(fp, v, "")
        a = np.array(Image.open(bp).convert("RGB"), dtype=np.float32)
        b = np.array(Image.open(fp).convert("RGB"), dtype=np.float32)
        mean_abs = float(np.mean(np.abs(a - b)))
        print(f"OFF_DIFF view={v} mean_abs={mean_abs:.4f}")

    # 7. PERFORMANCE across all 4 presets on heaviest view per track (all 12 FX ON)
    print("--- PERFORMANCE (ALL 12 FX ON) ---")
    for v in ("meadow_village", "frost_pass", "ember_yard"):
        for p in ("low", "medium", "high", "ultra"):
            out = run_look(TMP_DIR / f"perf_{v}_{p}.png", v, "1,2,3,4,5,6,7,8,9,10,11,12", preset=p)
            for line in out.splitlines():
                if "LOOK_METRICS" in line:
                    print(line)


if __name__ == "__main__":
    main()
