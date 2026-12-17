import json
import re
from pathlib import Path

root = Path(__file__).resolve().parents[1]
manifest_path = root / "content/tables/source/estate_scene_reference_manifest.json"
world_map = root / "content/references/world-map"
gallery_path = root / "content/references/estate-map-reference-review/index.html"
manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
locations = (world_map / "locations.js").read_text(encoding="utf-8-sig")
atlas = json.JSONDecoder().raw_decode(locations.split("window.WORLD_MAP =", 1)[1].lstrip())[0]
places = {point["id"]: point for point in atlas["points"]}


def asset(path):
    if not path.is_file():
        raise FileNotFoundError(path)
    return path.relative_to(root).as_posix()


for record in manifest["records"]:
    if record["type"] == "top_down_world_overview":
        record["comparison_game_image"] = asset(root / "content/maps/source/estate_atlas_chart.png")
        record["comparison_source_image"] = asset(world_map / "island-art.png")
    elif record["type"] == "grounded_scene_view":
        place = places[record["id"]]
        if place["name"] != record["name"]:
            raise ValueError(f"Map point mismatch at {record['id']}")
        record["comparison_game_image"] = asset(world_map / place["gameSrc"])
        record["comparison_source_thumbnail"] = asset(world_map / place["src"])

manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
rows = [record for record in manifest["records"] if record.get("type") == "grounded_scene_view"]
print(f"Linked {len(rows)} comparison pairs and the overview to the offline map.")

# The separate review report is optional. The interactive map needs no template.
if not gallery_path.is_file():
    raise SystemExit(0)
html = gallery_path.read_text(encoding="utf-8")

marker = "const rows="
start = html.index(marker) + len(marker)
end_marker = ";\nconst regionNames="
end = html.index(end_marker, start)
html = html[:start] + json.dumps(rows, ensure_ascii=False, separators=(",", ":")) + html[end:]

header_start = html.index('<header class="hero">')
header_end = html.index("</header>", header_start)
header = html[header_start:header_end]
paragraphs = re.findall(r"<p>.*?</p>", header)
if len(paragraphs) >= 2:
    header = header.replace(
        paragraphs[1],
        "<p>逐张并排对照原图与游戏视图。整体相似度≥30%可暂时放一边；模型相似度≥30%、布局相似度≥90%继续单独跟踪，保留未达项和原始分数。</p>",
    )
targets_start = header.index('<div class="targets">')
targets_end = header.index("</div>", targets_start) + len("</div>")
targets = '<div class="targets"><span class="pill">整体 ≥ 30%</span><span class="pill">模型 ≥ 30%</span><span class="pill">布局 ≥ 90%</span><span class="pill" id="overall-progress"></span><span class="pill" id="model-progress"></span><span class="pill" id="layout-progress"></span></div>'
header = header[:targets_start] + targets + header[targets_end:]
html = html[:header_start] + header + html[header_end:]

html = html.replace('r.similarity_review?.status === "pass" ? "通过"', 'r.similarity_review?.status === "pass" ? "可暂放"')
html = html.replace("三项达标 ${passed}/${rows.length} 张", "整体达标 ${passed}/${rows.length} 张")
overview = next(record for record in manifest["records"] if record.get("type") == "top_down_world_overview")
overview_review = overview["similarity_review"]
layout = overview_review.get("layout_similarity_percent")
overall = overview_review.get("overall_similarity_percent")
layout_label = "待复核" if layout is None else f"{layout}%（分项记录）"
overall_label = "待复核" if overall is None else f"{overall}%（验收≥30%，{'可暂放' if overview_review.get('status') == 'pass' else '未达标'}）"
summary_start = html.index('<p class="summary">', html.index('<section class="overview">'))
summary_end = html.index("</p>", summary_start) + len("</p>")
summary = f'<p class="summary">俯视总览：布局相似度 {layout_label}；整体相似度 {overall_label}。模型分数不适用。{overview_review.get("note", "")}</p>'
html = html[:summary_start] + summary + html[summary_end:]
gallery_path.write_text(html, encoding="utf-8")
overall_count = sum(record.get("similarity_review", {}).get("status") == "pass" for record in rows)
model_count = sum((record.get("similarity_review", {}).get("model_similarity_percent") or 0) >= 30 for record in rows)
layout_count = sum((record.get("similarity_review", {}).get("layout_similarity_percent") or 0) >= 90 for record in rows)
html = html.replace(
    'const passed=rows.filter(r=>r.similarity_review?.status==="pass").length;document.getElementById("review-progress").textContent=`整体达标 ${passed}/${rows.length} 张`;',
    'const overallPassed=rows.filter(r=>r.similarity_review?.status==="pass").length;const modelPassed=rows.filter(r=>(r.similarity_review?.model_similarity_percent||0)>=30).length;const layoutPassed=rows.filter(r=>(r.similarity_review?.layout_similarity_percent||0)>=90).length;document.getElementById("overall-progress").textContent=`整体 ${overallPassed}/${rows.length}`;document.getElementById("model-progress").textContent=`模型 ${modelPassed}/${rows.length}`;document.getElementById("layout-progress").textContent=`布局 ${layoutPassed}/${rows.length}`;'
)
gallery_path.write_text(html, encoding="utf-8")
print(f"Updated {len(rows)} locations: overall {overall_count}, model {model_count}, layout {layout_count} meet their thresholds.")
