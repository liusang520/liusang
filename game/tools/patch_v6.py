p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()

def rep(old, new):
    global s
    assert old in s, old[:60]
    s = s.replace(old, new, 1)

# ---------- 1. 资源与结构变量 ----------
rep('var med := 6',
'''var med := 6
var wood := 40
var tech := 0.0
var structures: Array = []
var build_choice := ""
var has_won := false''')

# ---------- 2. 建筑资源种类 ----------
rep('''				var kind := "scrap"
				var r2 := rng.randf()
				if r2 > 0.7:
					kind = "ammo"
				elif r2 > 0.42:
					kind = "food"''',
'''				var kind := "scrap"
				var r2 := rng.randf()
				if r2 > 0.86:
					kind = "tech"
				elif r2 > 0.7:
					kind = "ammo"
				elif r2 > 0.5:
					kind = "med"
				elif r2 > 0.28:
					kind = "food"
				elif r2 > 0.14:
					kind = "wood"''')

# ---------- 3. 名称表 ----------
rep('''func _kind_name(k: String) -> String:
	if k == "food":
		return "食物"
	if k == "ammo":
		return "弹药"
	if k == "med":
		return "药品"
	return "废料"''',
'''func _kind_name(k: String) -> String:
	if k == "food":
		return "食物"
	if k == "ammo":
		return "弹药"
	if k == "med":
		return "药品"
	if k == "wood":
		return "木料"
	if k == "tech":
		return "书籍"
	return "废料"


func _deposit(kind: String, n: int) -> void:
	if n <= 0:
		return
	if kind == "food":
		food += n
	elif kind == "ammo":
		ammo += n
	elif kind == "med":
		med += n
	elif kind == "wood":
		wood += n
	elif kind == "tech":
		tech += float(n)
	else:
		scrap += n''')

# ---------- 4. 搬运结算 ----------
rep('''		b["stock"] -= take
		if b["kind"] == "food":
			food += int(take)
		elif b["kind"] == "ammo":
			ammo += int(take)
		elif b["kind"] == "med":
			med += int(take)
		else:
			scrap += int(take)
		b["_acc"] = float(b.get("_acc", 0.0)) + take''',
'''		b["stock"] -= take
		b["_acc"] = float(b.get("_acc", 0.0)) + take
		var whole := int(floor(float(b["_acc"])))
		if whole > 0:
			b["_acc"] = float(b["_acc"]) - float(whole)
			_deposit(str(b["kind"]), whole)''')

# ---------- 5. 天亮结算 ----------
rep('''			day += 1
			_set_phase("day")
			scrap += 6
			food += 4
			_save_game()
			_toast("第 %d 天到来，补给 +6 废料 +4 食物" % day)''',
'''			day += 1
			_dawn()''')

# ---------- 6. 建造系统 ----------
_old_body = s[s.index('func _toggle_build() -> void:'):s.index('func _build_tower_at(')]
s = s.replace(_old_body, '''const BUILD_DEFS := {
	"tower": {"name": "哨塔", "scrap": 40, "wood": 0, "desc": "自动开火，压制夜袭"},
	"wall": {"name": "围墙", "scrap": 0, "wood": 15, "desc": "挡路、拖住丧尸"},
	"farm": {"name": "农场", "scrap": 25, "wood": 20, "desc": "每天 +8 食物"},
	"depot": {"name": "仓库", "scrap": 20, "wood": 15, "desc": "每天 +3 废料 +3 木料"},
	"lab": {"name": "研究台", "scrap": 45, "wood": 15, "desc": "每天 +3 研究，满 100 出疫苗"},
}


func _toggle_palette() -> void:
	build_palette.visible = not build_palette.visible


func _start_build(kind: String) -> void:
	var d: Dictionary = BUILD_DEFS[kind]
	if int(d["scrap"]) > scrap:
		_toast("%s需要 %d 废料" % [d["name"], int(d["scrap"])])
		return
	if int(d["wood"]) > wood:
		_toast("%s需要 %d 木料" % [d["name"], int(d["wood"])])
		return
	build_choice = kind
	build_mode = true
	build_palette.visible = false
	_toast("点地面放「%s」（营地 34 米内）" % d["name"])


func _place_selected(w: Vector3) -> void:
	if build_choice == "":
		build_mode = false
		return
	var center := Vector2(w.x, w.z)
	if center.length() > 34.0:
		_toast("太远了，要贴着营地建")
		return
	for t in towers:
		if t["node"].position.distance_to(Vector3(w.x, 0, w.z)) < 4.5:
			_toast("这里已经有塔了")
			return
	for st in structures:
		if st["node"].position.distance_to(Vector3(w.x, 0, w.z)) < 4.2:
			_toast("这里已经有建筑了")
			return
	var d: Dictionary = BUILD_DEFS[build_choice]
	scrap -= int(d["scrap"])
	wood -= int(d["wood"])
	var kind := build_choice
	build_choice = ""
	build_mode = false
	_make_structure(kind, w.x, w.z)
	_play_sfx(SFX_BUILD, -8.0)
	_save_game()
	_toast("%s建好了" % d["name"])


func _make_structure(kind: String, x: float, z: float) -> void:
	var n := Node3D.new()
	n.position = Vector3(x, 0, z)
	world_root.add_child(n)
	if kind == "tower":
		_build_tower_at(x, z)
		return
	if kind == "wall":
		box(n, Vector3(6.4, 1.9, 0.7), Vector3(0, 0.95, 0), Color(0.42, 0.3, 0.2))
		box(n, Vector3(0.8, 3.0, 0.8), Vector3(-3.0, 1.5, 0), Color(0.36, 0.26, 0.17))
		box(n, Vector3(0.8, 3.0, 0.8), Vector3(3.0, 1.5, 0), Color(0.36, 0.26, 0.17))
		box(n, Vector3(6.4, 0.3, 0.9), Vector3(0, 1.95, 0), Color(0.5, 0.36, 0.24), 0.2)
	elif kind == "farm":
		box(n, Vector3(6.4, 0.18, 6.4), Vector3(0, 0.09, 0), Color(0.25, 0.33, 0.18))
		for i in range(5):
			box(n, Vector3(5.6, 0.35, 0.45), Vector3(0, 0.3, -2.4 + i * 1.2), Color(0.38, 0.5, 0.22))
			box(n, Vector3(0.4, 0.12, 5.6), Vector3(-2.0 + i * 1.0, 0.55, 0), Color(0.3, 0.42, 0.18))
	elif kind == "depot":
		box(n, Vector3(4.6, 2.4, 4.6), Vector3(0, 1.2, 0), Color(0.34, 0.35, 0.37))
		box(n, Vector3(5.2, 0.25, 5.2), Vector3(0, 2.55, 0), Color(0.26, 0.3, 0.32))
		box(n, Vector3(1.6, 0.9, 0.12), Vector3(0, 1.9, -2.34), Color(0.55, 0.42, 0.22))
		var crate := spawn_model(n, "res://models/props/box-large.glb", 1.1, 0.2)
		if crate != null:
			crate.position = Vector3(-1.3, 0, -1.4)
	elif kind == "lab":
		box(n, Vector3(4.2, 3.4, 4.2), Vector3(0, 1.7, 0), Color(0.62, 0.65, 0.68))
		box(n, Vector3(4.6, 0.22, 4.6), Vector3(0, 3.5, 0), Color(0.4, 0.45, 0.48))
		cord(n, Vector3(0, 5.6, 0), Color(0.35, 0.5, 0.55))
		cyl(n, 0.12, 4.0, Vector3(0, 5.6, 0), Color(0.5, 0.55, 0.58))
	structures.append({"node": n, "type": kind})


func _dawn() -> void:
	_set_phase("day")
	var supply := 4
	var farm_gain := 0
	for st in structures:
		if st["type"] == "farm":
			farm_gain += 8
		elif st["type"] == "depot":
			supply += 3
			wood += 3
		elif st["type"] == "lab":
			tech += 3.0
	scrap += supply
	food += farm_gain
	var eat: int = int(ceil(survivors.size() * 1.2))
	food -= eat
	var msg := "第 %d 天 · 补给 +%d 废料" % [day, supply]
	if farm_gain > 0:
		msg += " · 农场 +%d 食物" % farm_gain
	msg += " · 口粮 -%d" % eat
	if food < 0:
		food = 0
		camp_hp = max(0.0, camp_hp - 8.0)
		msg += "（断粮，营地受损）"
	_toast(msg)
	if tech >= 100.0 and not has_won:
		_victory()
	_save_game()''')

rep('''	if build_mode:
		_try_place_tower(w)
		return''','''	if build_mode:
		_place_selected(w)
		return''')

# ---------- 8. 夜禁：工人回屋 ----------
rep('''	elif p == "night":
		phase_t = NIGHT_TIME''','''	elif p == "night":
		phase_t = NIGHT_TIME
		for u in survivors:
			if is_instance_valid(u) and str(u.get_meta("state", "")) == "work":
				var b: Dictionary = u.get_meta("job", {})
				if not b.is_empty():
					b["workers"] = max(0, int(b["workers"]) - 1)
				u.set_meta("job", {})
				u.set_meta("state", "return")''')

open(p, 'w', encoding='utf-8').write(s)
print('v6 core ok')
