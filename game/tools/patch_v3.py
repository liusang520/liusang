import io
p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()

def cut(a, b, new, keep_b=True):
    global s
    i = s.index(a)
    j = s.index(b, i + len(a))
    s = s[:i] + new + (s[j:] if keep_b else s[j + len(b):])

# ---------------- 常量 ----------------
s = s.replace('''const MAX_SURVIVORS := 6''', '''const MAX_SURVIVORS := 8
const UNIT_SPEED := 4.4
const UNIT_HP := 34.0
const UNIT_RANGE := 17.0
const UNIT_DMG := 4.0
const UNIT_CD := 0.9''')

s = s.replace('''var cam_dist := 46.0''', '''var cam_dist := 33.0''')
s = s.replace('''	cam.fov = 46.0''', '''	cam.fov = 43.0''')
s = s.replace('''var build_mode := false
var selected: Dictionary = {}''', '''var build_mode := false
var selected_units: Array = []
var unit_rings: Array = []''')

# ---------------- 城市 ----------------
city = '''# ---------------------------------------------------------------- 城市
func _gen_city() -> void:
	# 地面
	var ground := box(world_root, Vector3(460, 1, 460), Vector3(0, -0.5, 0), Color(0.2, 0.21, 0.22))
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.2, 0.21, 0.22)
	gm.roughness = 1.0
	ground.material_override = gm

	# 网格道路：深色路面 + 浅色中线
	for i in range(-7, 8):
		box(world_root, Vector3(460, 0.08, 6.0), Vector3(0, 0.04, i * LOT), Color(0.125, 0.13, 0.135))
		box(world_root, Vector3(6.0, 0.08, 460), Vector3(i * LOT, 0.04, 0), Color(0.125, 0.13, 0.135))
		box(world_root, Vector3(460, 0.1, 0.3), Vector3(0, 0.09, i * LOT), Color(0.33, 0.32, 0.29))
		box(world_root, Vector3(0.3, 0.1, 460), Vector3(i * LOT, 0.09, 0), Color(0.33, 0.32, 0.29))

	# 街区：整齐铺装 + 对齐建筑
	var lot_range := 6
	for gx in range(-lot_range, lot_range + 1):
		for gz in range(-lot_range, lot_range + 1):
			if Vector2(gx, gz).length() < 1.0:
				continue
			var cx := gx * LOT
			var cz := gz * LOT
			var block := 18.0
			box(world_root, Vector3(block, 0.1, block), Vector3(cx, 0.05, cz), Color(0.3, 0.31, 0.3))
			var layout := rng.randi_range(0, 2)
			var slots: Array = []
			var foot := 8.8
			if layout == 0:
				slots = [Vector2(0, 0)]
			elif layout == 1:
				slots = [Vector2(-4.5, 0), Vector2(4.5, 0)]
				foot = 7.2
			else:
				slots = [Vector2(0, -4.5), Vector2(0, 4.5)]
				foot = 7.2
			for sl in slots:
				var path: String = Models.CITY[rng.randi() % Models.CITY.size()]
				var node := Node3D.new()
				node.position = Vector3(cx + sl.x, 0, cz + sl.y)
				world_root.add_child(node)
				var rot := 0.0 if rng.randf() < 0.5 else PI * 0.5
				var tint := Color(1, 1, 1)
				var roll := rng.randf()
				if roll < 0.2:
					tint = Color(0.9, 0.92, 0.96)
				elif roll < 0.36:
					tint = Color(1.0, 0.95, 0.88)
				var m := spawn_building(node, path, foot, rot, tint)
				var rad := foot * 0.5 + 0.8
				var hh := 12.0
				if m != null:
					var sz: Vector3 = m.get_meta("size")
					rad = max(sz.x, sz.z) * 0.5 + 0.5
					hh = sz.y
				var kind := "scrap"
				var r2 := rng.randf()
				if r2 > 0.7:
					kind = "ammo"
				elif r2 > 0.42:
					kind = "food"
				buildings.append({
					"node": node,
					"pos": Vector3(node.position.x, 0, node.position.z),
					"h": hh,
					"rad": rad,
					"kind": kind,
					"cd": 0.0,
					"job": 0.0,
					"busy": false,
				})


func spawn_building(parent: Node3D, path: String, foot: float, rot_y: float, tint: Color) -> Node3D:
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var holder := Node3D.new()
	parent.add_child(holder)
	var inst: Node3D = ps.instantiate()
	holder.add_child(inst)
	var ab := _walk_aabb(inst, Transform3D.IDENTITY)
	var fw: float = max(0.001, max(ab.size.x, ab.size.z))
	var sc: float = foot / fw
	inst.scale = Vector3(sc, sc, sc)
	inst.position = Vector3(-(ab.position.x + ab.size.x * 0.5) * sc, -ab.position.y * sc, -(ab.position.z + ab.size.z * 0.5) * sc)
	holder.rotation.y = rot_y
	if tint.r != 1.0 or tint.g != 1.0 or tint.b != 1.0:
		_tint_node(inst, tint)
	holder.set_meta("size", Vector3(ab.size.x * sc, ab.size.y * sc, ab.size.z * sc))
	return holder


'''
cut('# ---------------------------------------------------------------- 城市', '# ---------------------------------------------------------------- 营地', city)

# ---------------- 营地幸存者 ----------------
units_init = '''	# 幸存者小队
	for i in range(3):
		var a := TAU * float(i) / 3.0 + 0.4
		_spawn_unit(Vector3(cos(a) * 5.5, 0, sin(a) * 5.5))

'''
cut('	# 幸存者\n\tfor i in range(3):', '	# 营地杂物', units_init)

# ---------------- 营地杂物（收敛） ----------------
deco = '''	# 营地杂物（整齐摆放）
	var deco := [
		["res://models/props/campfire-pit.glb", Vector3(-3.2, 0, 1.6), 1.1, 0.0],
		["res://models/props/barrel.glb", Vector3(6.4, 0, -4.2), 1.5, 0.0],
		["res://models/props/barrel-open.glb", Vector3(7.4, 0, -2.7), 1.4, 0.0],
		["res://models/props/box-large.glb", Vector3(-6.4, 0, -5.0), 1.5, 0.3],
		["res://models/props/box.glb", Vector3(-4.9, 0, -5.6), 1.0, 0.5],
		["res://models/props/workbench.glb", Vector3(4.6, 0, 7.4), 1.8, 0.0],
		["res://models/props/signpost.glb", Vector3(-8.6, 0, 6.0), 2.2, 0.0],
		["res://models/props/tent-canvas.glb", Vector3(-8.6, 0, -8.4), 2.4, -0.4],
		["res://models/props/tree-log.glb", Vector3(9.4, 0, 5.4), 1.2, 0.0],
		["res://models/props/tool-axe.glb", Vector3(3.3, 0, 7.2), 0.9, 0.2],
		["res://models/props/tool-hammer.glb", Vector3(5.6, 0, 7.6), 0.9, -0.3],
	]
	for d in deco:
		var md := spawn_model(camp, d[0], d[2], d[3])
		if md != null:
			md.position = d[1]

'''
cut('	# 营地杂物', '	# 营地照明', deco)

# ---------------- 幸存者 tick ----------------
surv = '''func _spawn_unit(pos: Vector3) -> Node3D:
	var camp := world_root.get_node_or_null("Camp")
	if camp == null:
		camp = world_root
	var s := Node3D.new()
	s.position = pos
	camp.add_child(s)
	spawn_model(s, Models.CHARS[survivors.size() % Models.CHARS.size()], 2.4, rng.randf() * TAU)
	s.set_meta("hp", UNIT_HP)
	s.set_meta("state", "idle")
	s.set_meta("dest", pos)
	s.set_meta("bld", {})
	s.set_meta("search", 0.0)
	s.set_meta("cd", 0.0)
	s.set_meta("home", pos)
	survivors.append(s)
	return s


func _clear_selection() -> void:
	for r in unit_rings:
		if is_instance_valid(r):
			r.queue_free()
	unit_rings.clear()
	selected_units.clear()


func _select_units(list: Array) -> void:
	_clear_selection()
	for u in list:
		if not is_instance_valid(u):
			continue
		selected_units.append(u)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.7
		tm.outer_radius = 0.95
		tm.rings = 14
		tm.ring_segments = 6
		ring.mesh = tm
		ring.material_override = mat(Color(0.85, 0.95, 0.4), 1.5)
		ring.rotation_degrees = Vector3(90, 0, 0)
		ring.position = Vector3(0, 0.12, 0)
		u.add_child(ring)
		unit_rings.append(ring)


func _nearest_zombie(pos: Vector3, max_d: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := max_d
	for z in zombies:
		var n: Node3D = z["n"]
		if not is_instance_valid(n):
			continue
		var d := Vector2(n.position.x - pos.x, n.position.z - pos.z).length()
		if d < bd:
			bd = d
			best = z
	return best


func _nearest_unit(pos: Vector3, max_d: float) -> Node3D:
	var best: Node3D = null
	var bd := max_d
	for u in survivors:
		if not is_instance_valid(u):
			continue
		var d := Vector2(u.position.x - pos.x, u.position.z - pos.z).length()
		if d < bd:
			bd = d
			best = u
	return best


func _unit_at(w: Vector3, max_d := 2.4) -> Node3D:
	var best: Node3D = null
	var bd := max_d
	for u in survivors:
		if not is_instance_valid(u):
			continue
		var d := Vector2(u.position.x - w.x, u.position.z - w.z).length()
		if d < bd:
			bd = d
			best = u
	return best


func _survivors_tick(delta: float) -> void:
	var lost: Array = []
	for s in survivors:
		if not is_instance_valid(s):
			lost.append(s)
			continue
		var hp: float = float(s.get_meta("hp", UNIT_HP))
		if hp <= 0.0:
			_damage_effect(s.position)
			_toast("一名幸存者倒下了")
			s.queue_free()
			lost.append(s)
			continue
		var st: String = s.get_meta("state", "idle")
		var dest: Vector3 = s.get_meta("dest", s.position) as Vector3
		if st == "goto" or st == "move":
			var dv := Vector3(dest.x - s.position.x, 0, dest.z - s.position.z)
			if dv.length() > 0.4:
				s.position += dv.normalized() * UNIT_SPEED * delta
				var b := dv.normalized()
				s.rotation.y = atan2(b.x, b.z)
			elif st == "goto":
				var bd: Dictionary = s.get_meta("bld", {})
				if not bd.is_empty() and not bd["busy"]:
					bd["busy"] = true
					bd["job"] = 6.0
					s.set_meta("state", "search")
					s.set_meta("search", 6.0)
				else:
					s.set_meta("state", "idle")
			else:
				s.set_meta("state", "idle")
		elif st == "search":
			var b2: Dictionary = s.get_meta("bld", {})
			var t: float = float(s.get_meta("search", 0.0)) - delta
			s.set_meta("search", t)
			if b2.is_empty() or not b2["busy"]:
				s.set_meta("state", "return")
				s.set_meta("dest", s.get_meta("home", Vector3.ZERO))
			elif t <= 0.0:
				b2["busy"] = false
				b2["cd"] = 26.0
				var got := rng.randi_range(10, 18)
				if b2["kind"] == "food":
					food += got
				elif b2["kind"] == "ammo":
					ammo += got
				else:
					scrap += got
				_toast("搜刮完成：+%d %s" % [got, "食物" if b2["kind"] == "food" else ("弹药" if b2["kind"] == "ammo" else "废料")])
				s.set_meta("state", "return")
				s.set_meta("dest", s.get_meta("home", Vector3.ZERO))
		elif st == "return":
			var dh := Vector3(dest.x - s.position.x, 0, dest.z - s.position.z)
			if dh.length() > 0.4:
				s.position += dh.normalized() * UNIT_SPEED * delta
				s.rotation.y = atan2(dh.x, dh.z)
			else:
				s.set_meta("state", "idle")
		# 自动开火
		var cd: float = float(s.get_meta("cd", 0.0)) - delta
		if cd <= 0.0:
			cd = 0.0
			if ammo > 0 and (phase == "night" or zombies.size() > 0):
				var tgt := _nearest_zombie(s.position, UNIT_RANGE)
				if not tgt.is_empty():
					tgt["hp"] -= UNIT_DMG
					ammo = max(0, ammo - 1)
					cd = UNIT_CD
					tgt["flash"] = 0.2
					_beam(s.position + Vector3(0, 1.6, 0), tgt["n"].position + Vector3(0, 1.1, 0))
					_play_sfx(SFX_SHOT, -12.0)
		s.set_meta("cd", cd)
	for s in lost:
		survivors.erase(s)
		if selected_units.has(s):
			selected_units.erase(s)


'''
cut('func _survivors_tick(delta: float) -> void:', '# ---------------------------------------------------------------- 特效', surv)

# ---------------- 丧尸 tick ----------------
zt = '''func _zombies_tick(delta: float) -> void:
	var dead: Array = []
	for z in zombies:
		var n: Node3D = z["n"]
		if not is_instance_valid(n):
			dead.append(z)
			continue
		var tgt := _nearest_unit(n.position, 30.0)
		var aim := Vector3.ZERO
		if tgt != null:
			aim = tgt.position
		var to := Vector3(aim.x - n.position.x, 0, aim.z - n.position.z)
		var dist := to.length()
		if tgt != null and dist < 2.1:
			# 攻击幸存者
			var hp: float = float(tgt.get_meta("hp", UNIT_HP)) - float(z["dmg"]) * delta
			tgt.set_meta("hp", hp)
			z["atk"] += delta
			if z["atk"] > 1.2:
				z["atk"] = 0.0
				_damage_effect(n.position)
				if groan_cd <= 0.0:
					groan_cd = 2.2
					_play_sfx("res://audio/groan.wav", -10.0)
		elif tgt == null and dist < 10.0:
			# 啃营地
			camp_hp -= float(z["dmg"]) * delta
			z["atk"] += delta
			if z["atk"] > 1.2:
				z["atk"] = 0.0
				_damage_effect(n.position)
				if groan_cd <= 0.0:
					groan_cd = 2.2
					_play_sfx("res://audio/groan.wav", -10.0)
		elif dist > 0.05:
			var dir := to.normalized()
			var np: Vector3 = n.position + dir * z["sp"] * delta
			np = _avoid_buildings(np)
			np.y = abs(sin(z["sp"] * 6.0 + np.x)) * 0.12
			n.position = np
			n.rotation.y = atan2(dir.x, dir.z)
		if z["hp"] <= 0.0:
			_damage_effect(n.position)
			n.queue_free()
			dead.append(z)
			scrap += 2
	for z in dead:
		zombies.erase(z)

	if camp_hp <= 0.0:
		camp_hp = 0.0
		_game_over()


'''
cut('func _zombies_tick(delta: float) -> void:', 'func _towers_tick(delta: float) -> void:', zt)

# ---------------- 交互 ----------------
tap = '''func _building_at(w: Vector3, max_d := 4.0) -> Dictionary:
	var best: Dictionary = {}
	var bd := 99.0
	for b in buildings:
		var bp: Vector3 = b["pos"]
		var d: float = max(0.0, Vector2(bp.x - w.x, bp.z - w.z).length() - float(b["rad"]))
		if d < max_d and d < bd:
			bd = d
			best = b
	return best


func _order_move(w: Vector3) -> void:
	var k := 0
	for u in selected_units:
		if not is_instance_valid(u):
			continue
		var a := TAU * float(k) / max(1.0, float(selected_units.size()))
		var p := Vector3(w.x + cos(a) * 1.4, 0, w.z + sin(a) * 1.4)
		u.set_meta("dest", p)
		u.set_meta("bld", {})
		u.set_meta("state", "move")
		k += 1
	_toast("移动指令：%d 人" % selected_units.size())


func _order_scavenge(b: Dictionary) -> void:
	if b["cd"] > 0.0:
		_toast("这栋楼刚被搜空，%d 秒后再来" % int(b["cd"]))
		return
	if b["busy"]:
		_toast("已经有人在这栋楼里搜刮")
		return
	var k := 0
	for u in selected_units:
		if not is_instance_valid(u):
			continue
		var rad: float = float(b["rad"]) + 1.6
		var a := TAU * float(k) / max(1.0, float(selected_units.size()))
		var p := Vector3(b["pos"].x + cos(a) * rad, 0, b["pos"].z + sin(a) * rad)
		u.set_meta("dest", p)
		u.set_meta("bld", b)
		u.set_meta("state", "goto")
		k += 1
	_toast("派 %d 人搜刮这栋楼" % selected_units.size())


func _handle_tap(sp: Vector2) -> void:
	var w := _screen_to_world(sp)
	if build_mode:
		_try_place_tower(w)
		return
	var u := _unit_at(w)
	if u != null:
		_select_units([u])
		return
	var b := _building_at(w)
	if not b.is_empty():
		if selected_units.is_empty():
			_toast("先点幸存者选中，再点建筑派他搜刮")
		else:
			_order_scavenge(b)
		return
	if not selected_units.is_empty():
		_order_move(w)
	else:
		_toast("点幸存者选中 · 点地面移动 · 点建筑搜刮")


'''
cut('func _handle_tap(sp: Vector2) -> void:', 'func _toggle_build', tap)

# ---------------- 招募 ----------------
add = '''func _add_survivor() -> void:
	var a := rng.randf() * TAU
	_spawn_unit(Vector3(cos(a) * 8.5, 0, sin(a) * 8.5))


'''
cut('func _add_survivor() -> void:', 'func _repair() -> void:', add)

# ---------------- UI：选中信息 + 全员 ----------------
s = s.replace('''	bar.add_child(_make_btn("建塔  %d 废料" % TOWER_COST, func(): _toggle_build()))''',
'''	bar.add_child(_make_btn("全员", func(): _select_units(survivors.duplicate())))
	bar.add_child(_make_btn("建塔  %d 废料" % TOWER_COST, func(): _toggle_build()))''')

s = s.replace('''	lbl_hp.text = "营地完整度 %d / %d" % [int(camp_hp), int(camp_max)]''',
'''	lbl_hp.text = "营地完整度 %d / %d" % [int(camp_hp), int(camp_max)]
	if selected_units.is_empty():
		lbl_phase.text += "\\n未选人"
	else:
		var hp_sum := 0.0
		for u in selected_units:
			if is_instance_valid(u):
				hp_sum += float(u.get_meta("hp", UNIT_HP))
		lbl_phase.text += "\\n已选 %d 人 · 体力 %d%%" % [selected_units.size(), int(100.0 * hp_sum / max(1.0, UNIT_HP * selected_units.size()))]''')

# 提示语
s = s.replace('''_toast("白天：点建筑派人搜刮，攒废料建塔，撑到夜晚")''',
'''_toast("选中幸存者 → 点建筑派人搜刮，点地面调动，夜里开枪守营")''')

# 相机平移范围
s = s.replace('cam_dist = clamp(cam_dist * (pinch_last / d), 22.0, 85.0)',
              'cam_dist = clamp(cam_dist * (pinch_last / d), 16.0, 68.0)')
s = s.replace('cam_target.x = clamp(cam_target.x, -70.0, 70.0)',
              'cam_target.x = clamp(cam_target.x, -52.0, 52.0)')
s = s.replace('cam_target.z = clamp(cam_target.z, -70.0, 70.0)',
              'cam_target.z = clamp(cam_target.z, -52.0, 52.0)')

# 移除不再使用的 selected 变量引用（若残留）
s = s.replace('\tselected = {}\n', '')
s = s.replace('\tselected = best\n', '')
s = s.replace('\tsel_ring.visible = true\n', '')
s = s.replace('\tsel_ring.position = Vector3(best["pos"].x, 0.2, best["pos"].z)\n', '')

open(p, 'w', encoding='utf-8').write(s)
print('patched v3')
