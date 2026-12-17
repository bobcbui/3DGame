"""Check the offline comparison gallery against the live estate atlas."""

import json
import math
from pathlib import Path


CONTENT = Path(__file__).resolve().parents[2] / "content"
GALLERY = CONTENT / "references/world-map"


def read_assignment(filename, variable):
    script = (GALLERY / filename).read_text(encoding="utf-8-sig")
    value = script.split(f"window.{variable} =", 1)[1].lstrip()
    return json.JSONDecoder().raw_decode(value)[0]


def check_gallery():
    atlas = json.loads((CONTENT / "tables/source/estate_atlas.json").read_text(encoding="utf-8-sig"))
    gallery = read_assignment("locations.js", "WORLD_MAP")
    cameras = read_assignment("cameras.js", "WORLD_CAMERAS")
    live = {point["id"]: point for point in atlas["points"]}
    views = {camera["id"]: camera for camera in cameras}
    places = gallery["points"] + gallery["travelPoints"]
    ids = {p["id"] for p in places}
    assert {p["id"] for p in gallery["points"]} == live.keys()
    assert len(ids) == len(places) == len(cameras) and ids == views.keys()
    assert (GALLERY / "island-art.png").is_file()
    assert (CONTENT / "maps/source/estate_atlas_chart.png").is_file()

    for point in places:
        key = point["id"]
        if key in live:
            for field in ("name", "region", "x", "y"):
                assert point[field] == live[key][field], (key, field)
        else:
            assert point["near"] in live, key
        for field, suffix in (("src", "art.png"), ("gameSrc", "game.jpg")):
            path = Path(point[field])
            assert path.name == f"{key:03d}-{suffix}", path
            assert path.parent.name.startswith(f"{point['region']+1:02d}-"), path
            image = (GALLERY / path).resolve()
            assert image.is_relative_to(GALLERY) and image.stat().st_size > 0, image

        camera = views[key]
        assert camera["prompt"].startswith(point["name"]), key
        assert 0 < camera["fov"] < 180 and 0 <= camera["time"] < 24, key
        x, y, z = (b - a for a, b in zip(camera["eye"], camera["aim"], strict=True))
        yaw = math.degrees(math.atan2(x, -z))
        pitch = math.degrees(math.atan2(y, math.hypot(x, z)))
        assert abs(math.remainder(yaw - camera["heading"], 360)) < 0.01, key
        assert abs(pitch - camera["pitch"]) < 0.01, key
    print(f"WORLD_MAP_OK {len(places)} places, {2 * len(places)} images")


if __name__ == "__main__":
    check_gallery()
