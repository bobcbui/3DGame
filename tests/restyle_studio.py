from pathlib import Path
p = Path(__file__).resolve().parents[1] / "scripts" / "studio.gd"
s = p.read_text(encoding="utf-8")
palette = {
    '302b3c':'f3ead8', '938b9e':'aab9cc', '7b659e':'d9bf89', 'e9e4ee':'405372',
    'f5f3f8':'12243d', 'fdfcfe':'1b2c46', 'e8e3ee':'405372', 'f7f5fa':'243752',
    'e8e2ee':'405372', 'eee8f5':'334b69', 'e6dced':'3a526e', 'ece7f2':'1c304b',
    'e9e1f2':'354d67', '90859e':'aab9cc', 'eae4f2':'2a405b', 'fcfbfd':'263e58',
    'f9f6fc':'384b61', 'f0ecf5':'20344e', 'f3f0f7':'30435d', 'e9e4ef':'3d506d',
    'eee7f6':'485672', 'f6f3f9':'243752', 'f5f2f8':'233c57', 'bab2c4':'879eb8',
    'eee9f3':'29445e', 'cdc3da':'405a77', 'e5dfec':'3a526e'
}
for a,b in palette.items():
    s = s.replace(a,b)
s = s.replace('preload("res://scripts/avatar.gd")', 'preload("res://scripts/rigged_avatar.gd")')
p.write_text(s, encoding="utf-8")
