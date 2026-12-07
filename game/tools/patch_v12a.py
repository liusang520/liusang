p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()
T = '\t'

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------- 尺寸 ----------
R('''	"wall": Vector3(6.4, 1.9, 0.8),
	"gate": Vector3(6.4, 2.7, 1.0),''','''	"wall": Vector3(6.4, 1.9, 0.8),
	"wall_wire": Vector3(6.4, 1.4, 0.3),
	"wall_metal": Vector3(6.4, 2.2, 0.6),
	"wall_brick": Vector3(6.4, 2.5, 0.9),
	"gate": Vector3(6.4, 2.7, 1.0),
	"gate_fort": Vector3(6.4, 3.4, 1.2),
	"antenna": Vector3(2.4, 8.0, 2.4),''')

# ---------- 建造定义 ----------
R('''	"tower": {"name": "哨塔", "scrap": 40, "wood": 0, "time": 16.0, "desc": "自动开火，压制夜袭"},
	"wall": {"name": "围墙", "scrap": 0, "wood": 15, "time": 7.0, "desc": "挡路、拖住丧尸", "hp": 400.0},
	"gate": {"name": "大门", "scrap": 15, "wood": 25, "time": 12.0, "desc": "厚门，自己人进出、丧尸得啃半天", "hp": 1600.0},
	"farm": {"name": "农场", "scrap": 25, "wood": 20, "time": 14.0, "desc": "每天 +8 食物"},
	"depot": {"name": "仓库", "scrap": 20, "wood": 15, "time": 12.0, "desc": "每天 +3 废料 +3 木料"},
	"lab": {"name": "研究台", "scrap": 45, "wood": 15, "time": 18.0, "desc": "每天 +3 研究，满 100 出疫苗"},''',
'''	"tower": {"name": "哨塔", "scrap": 40, "wood": 0, "time": 16.0, "desc": "自动开火，压制夜袭"},
	"wall_wire": {"name": "铁丝网", "scrap": 0, "wood": 6, "time": 5.0, "desc": "最便宜，只能挡几步", "hp": 120.0},
	"wall": {"name": "木栅栏", "scrap": 0, "wood": 15, "time": 7.0, "desc": "便宜耐啃，前期主力", "hp": 400.0},
	"gate": {"name": "木门", "scrap": 15, "wood": 25, "time": 12.0, "desc": "厚门，自己人进出、丧尸得啃半天", "hp": 1600.0},
	"wall_metal": {"name": "金属墙", "scrap": 25, "wood": 10, "time": 10.0, "desc": "铁皮加固，耐久翻倍", "hp": 900.0},
	"wall_brick": {"name": "砖墙", "scrap": 40, "wood": 20, "time": 16.0, "desc": "最抗啃的普通墙", "hp": 1600.0},
	"gate_fort": {"name": "要塞门", "scrap": 60, "wood": 40, "time": 24.0, "desc": "带塔位的重门，能守六个人", "hp": 3500.0},
	"farm": {"name": "农场", "scrap": 25, "wood": 20, "time": 14.0, "desc": "每天 +8 食物，冬天减半"},
	"depot": {"name": "仓库", "scrap": 20, "wood": 15, "time": 12.0, "desc": "每天 +3 废料 +3 木料"},
	"lab": {"name": "研究台", "scrap": 45, "wood": 15, "time": 18.0, "desc": "每天 +3 研究，满 100 出疫苗"},
	"antenna": {"name": "无线电塔", "scrap": 50, "wood": 20, "time": 20.0, "desc": "每两天广播招一名幸存者", "hp": 400.0},''')

# ---------- 建造菜单分组 ----------
R('''	for k in BUILD_DEFS.keys():
		var d: Dictionary = BUILD_DEFS[k]
		var cost := ""''','''	var shown_def := false
	var shown_prod := false
	for k in BUILD_DEFS.keys():
		var d: Dictionary = BUILD_DEFS[k]
		if not shown_def and not k.begins_with("farm") and k != "depot" and k != "lab" and k != "antenna":
			var sec1 := Label.new()
			sec1.text = "— 防御工事 —"
			sec1.add_theme_font_size_override("font_size", 14)
			sec1.add_theme_color_override("font_color", Color(0.62, 0.78, 0.86))
			bp.add_child(sec1)
			shown_def = true
		if not shown_prod and (k.begins_with("farm") or k == "depot" or k == "lab" or k == "antenna"):
			var sec2 := Label.new()
			sec2.text = "— 生产与侦察 —"
			sec2.add_theme_font_size_override("font_size", 14)
			sec2.add_theme_color_override("font_color", Color(0.85, 0.85, 0.6))
			bp.add_child(sec2)
			shown_prod = true
		var cost := ""''')
R('''		var row := _small_btn("%s   %s" % [d["name"], cost.strip_edges()], func(): _start_build(k), 560, 40)''',
'''		var row := _small_btn("%s   %s" % [d["name"], cost.strip_edges()], func(): _start_build(k), 560, 34)''')

# ---------- 三种墙的造型 ----------
R('''	if kind == "wall":
		box(n, Vector3(6.4, 1.9, 0.7), Vector3(0, 0.95, 0), Color(0.42, 0.3, 0.2))
		box(n, Vector3(0.8, 3.0, 0.8), Vector3(-3.0, 1.5, 0), Color(0.36, 0.26, 0.17))
		box(n, Vector3(0.8, 3.0, 0.8), Vector3(3.0, 1.5, 0), Color(0.36, 0.26, 0.17))
		box(n, Vector3(6.4, 0.3, 0.9), Vector3(0, 1.95, 0), Color(0.5, 0.36, 0.24), 0.2)''',
'''	if kind == "wall":
		box(n, Vector3(6.4, 1.9, 0.7), Vector3(0, 0.95, 0), Color(0.42, 0.3, 0.2))
		box(n, Vector3(0.8, 3.0, 0.8), Vector3(-3.0, 1.5, 0), Color(0.36, 0.26, 0.17))
		box(n, Vector3(0.8, 3.0, 0.8), Vector3(3.0, 1.5, 0), Color(0.36, 0.26, 0.17))
		box(n, Vector3(6.4, 0.3, 0.9), Vector3(0, 1.95, 0), Color(0.5, 0.36, 0.24), 0.2)
	elif kind == "wall_wire":
		for i in range(4):
			box(n, Vector3(0.4, 1.4, 0.4), Vector3(-2.7 + i * 1.8, 0.7, 0), Color(0.42, 0.42, 0.4))
		for j in range(3):
			box(n, Vector3(6.4, 0.06, 0.06), Vector3(0, 0.5 + j * 0.4, 0), Color(0.62, 0.62, 0.6), 0.3)
		box(n, Vector3(6.4, 0.06, 0.06), Vector3(0, 0.5, 0), Color(0.62, 0.62, 0.6), 0.3)
	elif kind == "wall_metal":
		box(n, Vector3(6.4, 2.2, 0.5), Vector3(0, 1.1, 0), Color(0.52, 0.55, 0.58), 0.25)
		for i in range(6):
			box(n, Vector3(0.16, 0.16, 0.12), Vector3(-2.6 + i * 1.04, 1.8, 0.3), Color(0.72, 0.75, 0.78))
		box(n, Vector3(0.55, 2.7, 0.55), Vector3(-3.1, 1.35, 0), Color(0.4, 0.43, 0.46))
		box(n, Vector3(0.55, 2.7, 0.55), Vector3(3.1, 1.35, 0), Color(0.4, 0.43, 0.46))
	elif kind == "wall_brick":
		box(n, Vector3(6.4, 2.5, 0.8), Vector3(0, 1.25, 0), Color(0.55, 0.31, 0.24))
		for i in range(6):
			box(n, Vector3(1.0, 0.2, 0.86), Vector3(-2.5 + i * 1.04, 0.6, 0), Color(0.48, 0.27, 0.21), 0.1)
			box(n, Vector3(1.0, 0.2, 0.86), Vector3(-2.5 + i * 1.04, 1.5, 0), Color(0.48, 0.27, 0.21), 0.1)
		box(n, Vector3(6.6, 0.18, 0.95), Vector3(0, 2.58, 0), Color(0.7, 0.7, 0.68), 0.1)
	elif kind == "gate_fort":
		box(n, Vector3(6.4, 3.4, 1.1), Vector3(0, 1.7, 0), Color(0.42, 0.45, 0.48), 0.2)
		box(n, Vector3(1.4, 4.2, 1.5), Vector3(-3.2, 2.1, 0), Color(0.34, 0.36, 0.39))
		box(n, Vector3(1.4, 4.2, 1.5), Vector3(3.2, 2.1, 0), Color(0.34, 0.36, 0.39))
		for i in range(3):
			box(n, Vector3(5.6, 0.22, 1.2), Vector3(0, 0.9 + i * 1.2, 0), Color(0.28, 0.3, 0.33), 0.1)
		box(n, Vector3(2.4, 0.5, 0.3), Vector3(0, 3.75, -0.7), Color(0.9, 0.68, 0.28), 0.4)
	elif kind == "antenna":
		cyl(n, 0.5, 6.0, Vector3(0, 3.0, 0), Color(0.55, 0.58, 0.6))
		box(n, Vector3(3.0, 0.2, 0.4), Vector3(0, 5.4, 0), Color(0.72, 0.75, 0.78))
		box(n, Vector3(0.4, 0.2, 3.0), Vector3(0, 5.0, 0), Color(0.72, 0.75, 0.78))
		box(n, Vector3(1.6, 0.12, 1.6), Vector3(0, 6.2, 0), Color(0.35, 0.6, 0.7), 0.5)''')

# 结构面板名称 / 血条
R('var hp_map := {"wall": 400.0, "farm": 520.0, "depot": 600.0, "lab": 460.0}',
  'var hp_map := {"wall": 400.0, "wall_wire": 120.0, "wall_metal": 900.0, "wall_brick": 1600.0, "gate": 1600.0, "gate_fort": 3500.0, "farm": 520.0, "depot": 600.0, "lab": 460.0, "antenna": 400.0}')
R('var names := {"tower": "哨塔", "wall": "围墙", "gate": "大门", "farm": "农场", "depot": "仓库", "lab": "研究台"}',
  'var names := {"tower": "哨塔", "wall": "木栅栏", "wall_wire": "铁丝网", "wall_metal": "金属墙", "wall_brick": "砖墙", "gate": "木门", "gate_fort": "要塞门", "farm": "农场", "depot": "仓库", "lab": "研究台", "antenna": "无线电塔", "tower_ruin": "哨塔废墟"}')

# ---------- 墙类判定与碰撞 ----------
R('''func _wall_near(pos: Vector3, r: float) -> Variant:
	for st in structures:
		if st["type"] != "wall" and st["type"] != "gate":
			continue''','''func _wall_near(pos: Vector3, r: float) -> Variant:
	for st in structures:
		if not _is_wall_like(str(st["type"])):
			continue''')
R('''func _slide_walls(pos: Vector3, r: float) -> Vector3:
	var p := pos
	for st in structures:
		if st["type"] != "wall":
			continue''','''func _slide_walls(pos: Vector3, r: float) -> Vector3:
	var p := pos
	for st in structures:
		if not _is_wall_like(str(st["type"])):
			continue''')
R('func _wall_near(pos: Vector3, r: float) -> Variant:', '''func _is_wall_like(kind: String) -> bool:
	return kind == "wall" or kind == "wall_wire" or kind == "wall_metal" or kind == "wall_brick" or kind == "gate" or kind == "gate_fort"


func _wall_near(pos: Vector3, r: float) -> Variant:''')

# 面板里墙/门不显示工人与改造
R('	st_row_worker.visible = not tower and kind != "wall" and kind != "gate"',
  '	st_row_worker.visible = not tower and not _is_wall_like(kind)')
R('	st_btn_convert.visible = not tower and kind != "farm"',
  '	st_btn_convert.visible = not tower and kind != "farm" and not _is_wall_like(kind)')

open(p, 'w', encoding='utf-8').write(s)
print('v12a ok')
