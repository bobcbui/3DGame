"""Fetch CC0 VRoid beta samples and preserve their embedded provenance."""
import json
import struct
import urllib.request
import base64
import io
from PIL import Image
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "content/models/source/characters"
OUT.mkdir(parents=True, exist_ok=True)

def prepare(name):
    target = OUT / f"{name}.glb"
    url = f"https://raw.githubusercontent.com/madjin/vrm-samples/master/vroid/beta/{name}.vrm"
    existing = target.read_bytes() if target.exists() else b""
    if len(existing) < 12 or struct.unpack_from("<I", existing, 8)[0] != len(existing):
        sha = {"Sendagaya_Shino": "91f7c9e9ec990efb9de305e4c1d0e32a46498830", "Victoria_Rubin": "3c59603eee2028756ed41ed4930dca6d99330f1e"}[name]
        request = urllib.request.Request(f"https://api.github.com/repos/madjin/vrm-samples/git/blobs/{sha}", headers={"User-Agent": "MorphStudio"})
        with urllib.request.urlopen(request, timeout=45) as response:
            blob = json.load(response)
        target.write_bytes(base64.b64decode(blob["content"]))
    data = target.read_bytes()
    length = struct.unpack_from("<I", data, 12)[0]
    gltf = json.loads(data[20:20 + length])
    meta = gltf["extensions"]["VRM"]["meta"]
    print(name, json.dumps(meta, ensure_ascii=False))
    binary = 28 + length
    thumb = gltf["images"][gltf["textures"][meta["texture"]]["source"]]
    if "bufferView" in thumb:
        view = gltf["bufferViews"][thumb["bufferView"]]
        start = binary + view.get("byteOffset", 0)
        Image.open(io.BytesIO(data[start:start + view["byteLength"]])).save(OUT / f"{name}-thumbnail.png")
    (OUT / f"{name}-source.json").write_text(json.dumps({"source": url, "meta": meta}, indent=2, ensure_ascii=False), encoding="utf-8")

if __name__ == "__main__":
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(max_workers=2) as pool:
        list(pool.map(prepare, ["Sendagaya_Shino", "Victoria_Rubin"]))
