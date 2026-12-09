"""Rebuild shipped mesh banks from the editable model recipes on Windows."""
import argparse
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
TOOLS = Path(__file__).resolve().parent
BLENDER = Path(r"C:\Program Files\Blender Foundation\Blender 4.5\blender-launcher.exe")


def blender(exe, script, args, stage):
    # The Windows launcher can return before its background Blender process.
    result = stage / (script.stem + ".done")
    log = stage / (script.stem + ".log")
    result.unlink(missing_ok=True)
    driver = stage / "driver.py"
    driver.write_text(
        "import contextlib, pathlib, runpy, sys, traceback\n"
        "script, log, marker, *args = sys.argv[sys.argv.index('--')+1:]\n"
        "with open(log, 'w', encoding='utf-8') as f, contextlib.redirect_stdout(f), contextlib.redirect_stderr(f):\n"
        "    sys.argv = [script, '--', *args]\n"
        "    try:\n"
        "        runpy.run_path(script, run_name='__main__')\n"
        "    except Exception:\n"
        "        traceback.print_exc(); f.flush(); pathlib.Path(marker).write_text('failed'); raise\n"
        "    f.flush(); pathlib.Path(marker).write_text('ok')\n", encoding="utf-8")
    process = subprocess.Popen([exe, "--background", "--factory-startup", "--python-exit-code", "1",
                                "--python", driver, "--", script, log, result, *args], cwd=ROOT)
    deadline = time.monotonic() + 180
    while not result.exists() and time.monotonic() < deadline and process.poll() in (None, 0):
        time.sleep(0.2)
    if log.exists():
        print(log.read_text(encoding="utf-8"))
    if not result.exists() or result.read_text() != "ok":
        raise RuntimeError(f"Blender did not finish {script.name}")


def godot(exe, args, log, marker=None, graphical=False, env=None):
    display = ["--windowed", "--resolution", "800x640"] if graphical else ["--headless"]
    proc = subprocess.run([exe, *display, "--path", ROOT, "--log-file", log, *args], cwd=ROOT, timeout=180, env=env)
    output = log.read_text(encoding="utf-8")
    if proc.returncode or "ERROR:" in output or (marker and marker not in output):
        raise RuntimeError(output)


def finish_cultivation_native(exe, godot_exe, stage):
    exchange = ["--script", "res://tests/blender/cultivation_surfaces.gd", "--"]
    godot(godot_exe, [*exchange, "capture", stage], stage / "surface-capture.log", "CULTIVATION_SURFACES capture")
    blender(exe, TOOLS / "finish_cultivation.py", ["native", stage], stage)
    godot(godot_exe, [*exchange, "apply", stage], stage / "surface-apply.log", "CULTIVATION_SURFACES apply")
    godot(godot_exe, [*exchange, "verify", stage], stage / "surface-verify.log", "CULTIVATION_SURFACES verify")
    install_cultivation_models(stage)


def install_cultivation_models(stage):
    directory = ROOT / "games/cultivation/assets/models"
    for target in sorted(directory.iterdir()):
        baked = stage / target.name
        if target.suffix not in (".scn",".res") or not baked.is_file():
            continue
        pending = target.with_suffix(target.suffix + ".tmp")
        shutil.copyfile(baked, pending)
        os.replace(pending, target)


def import_character_meshes(options, stage, coarse=False):
    # Godot 4's headless editor has no per-file reimport switch. Invalidate
    # only the two generated scene cache files owned by these source GLBs.
    cache = (ROOT / ".godot/imported").resolve()
    for name in ("Victoria_Rubin", "Sendagaya_Shino"):
        for path in cache.glob(name + ".glb-*.scn"):
            if path.resolve().parent != cache:
                raise ValueError("Unexpected import cache path")
            path.unlink()
    env = os.environ.copy()
    env["MORPH_IMPORT_SOURCE_MESH"] = "1" if coarse else "0"
    godot(options.godot, ["--editor", "--import"], stage / ("source-import.log" if coarse else "detail-import.log"), env=env)


def build_character_detail(options, stage, source_imported=False):
    directory = TOOLS / "character_detail"
    targets = {name + ".res": directory for name in ("Victoria_Rubin", "Sendagaya_Shino")}
    for name in ("victoria", "shino"):
        targets[name + ".res"] = ROOT / "assets/characters/equipment"
        targets["wardrobe_" + name + ".res"] = ROOT / "games/cultivation/assets/models"
    try:
        if not source_imported:
            import_character_meshes(options, stage, coarse=True)
        script = ["--script", "res://tests/blender/character_detail/exchange.gd", "--"]
        godot(options.godot, [*script, "capture", stage], stage / "detail-source.log", "CHARACTER_DETAIL_OK capture")
        blender(options.blender, directory / "refine.py", [stage], stage)
        godot(options.godot, [*script, "install", stage], stage / "detail-pack.log", "CHARACTER_DETAIL_OK install")
        for name, folder in targets.items():
            pending = folder / (name + ".tmp")
            shutil.copyfile(stage / name, pending)
            os.replace(pending, folder / name)
    finally:
        import_character_meshes(options, stage)


def build_illustrated_scenery(options, stage):
    # Use the original sculpted silhouettes, roof profiles and vertex-painted materials.
    recipes = [
        ("illustrated_scenery", [ROOT]), ("settlement_houses", []),
        ("yunling_range", []), ("yunling_garden", []), ("yunling_garden_scenery", []),
        ("yunling_folk", []), ("yunling_relics", []), ("sect_courtyard", []),
        ("summit_landmarks", []), ("cargo_deck_props", []), ("shooter_ruins", []), ("shooter_heavy_weapons", []), ("starlamp_fort", []),
        ("race_course_props", []),
    ]
    for name, args in recipes:
        blender(options.blender, TOOLS / (name + ".py"), args, stage)
    assets = ROOT / "games/cultivation/assets"
    blender(options.blender, TOOLS / "bake_model_pigment.py", [ROOT], stage)
    for group in ["houses", "models"]:
        blender(options.blender, TOOLS / "finish_cultivation.py", ["glb", assets / group], stage)
    godot(options.godot, ["--editor", "--import"], stage / "scenery-import.log")
    godot(options.godot, ["--script", "res://tests/blender/bake_field_trees.gd"],
          stage / "field-geometry.log", "FIELD_TREES_BAKED 0")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path, help="Godot 4.7 executable")
    parser.add_argument("--blender", type=Path, default=BLENDER)
    parser.add_argument("--lakeside", action="store_true", help="Rebuild the lakeside manor, galleries, grounds and collectibles")
    parser.add_argument("--characters-in", type=Path, help="Optional directory of original VRoid GLBs")
    parser.add_argument("--rebuild-base", action="store_true", help="Also rebuild the underlying legacy mesh banks before rebuilding the illustrated scenery")
    parser.add_argument("--character-detail", action="store_true", help="Rebake high-detail characters and any new fitted garments")
    options = parser.parse_args()
    if options.characters_in and not options.rebuild_base:
        parser.error("--characters-in requires --rebuild-base")
    with tempfile.TemporaryDirectory(prefix="morph-meshes-") as temp:
        stage = Path(temp)
        if options.lakeside:
            blender(options.blender, TOOLS / "lakeside_manor.py", [], stage)
            blender(options.blender, TOOLS / "estate_fieldwork.py", [], stage)
            blender(options.blender, TOOLS / "estate_pastimes.py", [], stage)
            godot(options.godot, ["--editor", "--import"], stage / "lakeside-import.log")
            return
        if not options.rebuild_base:
            if options.character_detail:
                build_character_detail(options, stage)
                return
            build_illustrated_scenery(options, stage)
            return
        if options.characters_in:
            baked = stage / "characters"
            blender(options.blender, TOOLS / "prepare_characters.py", [options.characters_in.resolve(), baked], stage)
            for model in baked.glob("*.glb"):
                target = ROOT / "assets/characters" / model.name
                pending = target.with_suffix(".tmp")
                shutil.copyfile(model, pending)
                os.replace(pending, target)
        blender(options.blender, TOOLS / "bake_hair_material.py", [ROOT], stage)
        build_illustrated_scenery(options, stage)
        subprocess.run([sys.executable, ROOT / "tests/terrain/generate_yunling.py"], cwd=ROOT, check=True)
        blender(options.blender, TOOLS / "finish_cultivation.py",
                ["joinery", ROOT / "games/cultivation/assets/joinery"], stage)
        import_character_meshes(options, stage, coarse=True)
        godot(options.godot, ["--script", "res://tests/blender/bake_overworld_chart.gd"], stage / "chart.log", "WORLD_CHART")
        godot(options.godot, ["--editor", "--import"], stage / "chart-import.log")
        blender(options.blender, TOOLS / "sculpt_beasts.py", [stage], stage)
        rigid = TOOLS / "rigid_geometry.py"
        blender(options.blender, rigid, [stage], stage)
        recipe = ["--script", "res://tests/blender/bake_models.gd", "--"]
        godot(options.godot, [*recipe, "capture", stage], stage / "capture.log", "success=true")
        blender(options.blender, rigid, [stage], stage)
        godot(options.godot, [*recipe, "pack", stage], stage / "pack.log", "success=true")
        godot(options.godot, ["--script", "res://tests/blender/bake_island_clothing.gd"],
              stage / "wardrobe.log", "MORPH_ISLAND_CLOTH_BAKED")
        finish_cultivation_native(options.blender, options.godot, stage)
        build_character_detail(options, stage, source_imported=True)
        godot(options.godot, ["--script", "res://tests/model_bake_checks.gd", "--quit-after", "200"],
              stage / "check.log", "MORPH_MODEL_BAKE_OK")


if __name__ == "__main__":
    main()
