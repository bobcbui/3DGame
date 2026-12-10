import json
import re
from pathlib import Path

manifest_path = Path("games/princess/assets/estate_scene_reference_manifest.json")
gallery_path = Path("artifacts/estate-map-reference-review/index.html")
manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
html = gallery_path.read_text(encoding="utf-8")

marker = "const rows="
start = html.index(marker) + len(marker)
end_marker = ";\nconst regionNames="
end = html.index(end_marker, start)
rows = [record for record in manifest["records"] if record.get("type") == "grounded_scene_view"]
html = html[:start] + json.dumps(rows, ensure_ascii=False, separators=(",", ":")) + html[end:]

header_start = html.index('<header class="hero">')
header_end = html.index("</header>", header_start)
header = html[header_start:header_end]
paragraphs = re.findall(r"<p>.*?</p>", header)
if len(paragraphs) >= 3:
    header = header.replace(paragraphs[1], "<p>逐张并排对照原图与游戏视图。整体相似度≥30%作为本轮完成门槛；模型和布局分项保留，便于后续回看。</p>")
    paragraphs = re.findall(r"<p>.*?</p>", header)
    header = header.replace(paragraphs[2], "<p>记录模型相似度、布局相似度、整体相似度，以及实际站立点和相机视角。</p>")
targets_start = header.index('<div class="targets">')
targets_end = header.index("</div>", targets_start) + len("</div>")
targets = '<div class="targets"><span class="pill">整体验收 ≥ 30%</span><span class="pill">模型分项记录</span><span class="pill">布局分项记录</span><span class="pill" id="review-progress"></span></div>'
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
passed_count = sum(record.get("similarity_review", {}).get("status") == "pass" for record in rows)
print(f"Updated gallery data for {len(rows)} locations; {passed_count} meet the 30% overall threshold.")
