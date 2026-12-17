"""Extract the eye materials from the local VRM exports listed below."""
import hashlib
import json
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ["model.vrm", "studio_eye_02.vrm", "studio_eye_03.vrm", "male1.vrm"] + [
    f"studio_eye_{i:02}.vrm" for i in range(5, 11)
]
ROLES = {"EyeIris": "iris", "EyeHighlight": "highlight", "FaceEyeline": "line"}


def main():
    destination = ROOT / "content/textures/source/vroid"
    destination.mkdir(parents=True, exist_ok=True)
    iris_hashes = set()
    for index, name in enumerate(SOURCES):
        data = (ROOT / "content/models/source/local/avatars" / name).read_bytes()
        size = struct.unpack_from("<I", data, 12)[0]
        document = json.loads(data[20:20 + size])
        binary_start = 20 + size + 8
        found = set()
        for material in document["materials"]:
            role = next((label for key, label in ROLES.items() if key in material["name"]), None)
            texture = material.get("pbrMetallicRoughness", {}).get("baseColorTexture")
            if not role or not texture:
                continue
            image = document["images"][document["textures"][texture["index"]]["source"]]
            view = document["bufferViews"][image["bufferView"]]
            start = binary_start + view.get("byteOffset", 0)
            pixels = data[start:start + view["byteLength"]]
            if image.get("mimeType") != "image/png":
                raise ValueError(f"Expected PNG: {name} {role}")
            (destination / f"studio_eye_{index}_{role}.png").write_bytes(pixels)
            found.add(role)
            if role == "iris":
                iris_hashes.add(hashlib.sha256(pixels).digest())
        if "iris" not in found:
            raise ValueError(f"Missing iris: {name}")
        print(index, name, sorted(found))
    if len(iris_hashes) != len(SOURCES):
        raise ValueError("Duplicate iris textures")


if __name__ == "__main__":
    main()
