import re
p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()

def cut(a, b, new):
    global s
    i = s.index(a)
    j = s.index(b, i + len(a))
    s = s[:i] + new + s[j:]

# ---------- 变量 ----------
s = s.replace('''var build_mode := false
var selected_units: Array = []
var unit_rings: Array = []''',
'''var build_mode := false
var selected_units: Array = []
var unit_rings: Array = []
var time_scale := 1.0
var focus_bld: Dictionary = {}
var squads: Array = [[], [], []]

# ui refs
var lbl_pop: Label
var lbl_clock: Label
var btn_speed: Array = []
var task_labels: Array = []
var tasks: Array = []
var bld_panel: PanelContainer
var bld_title: Label
var bld_sub: Label
var bld_stock: Label
var bld_workers: Label
var bld_bar: ProgressBar
var bld_prio: Array = []
var unit_panel: VBoxContainer''')

# ---------- 建筑数据：库存/优先级/工人 ----------
s = s.replace('''				buildings.append({
					"node": node,
					"pos": Vector3(node.position.x, 0, node.position.z),
					"h": hh,
					"rad": rad,
					"kind": kind,
					"cd": 0.0,
					"job": 0.0,
					"busy": false,
				})''',
'''				var stock_max := float(rng.randi_range(46, 88))
				buildings.append({
					"node": node,
					"pos": Vector3(node.position.x, 0, node.position.z),
					"h": hh,
					"rad": rad,
					"kind": kind,
					"stock": stock_max,
					"stock_max": stock_max,
					"workers": 0,
					"prio": 1,
					"busy": false,
					"cd": 0.0,
				})''')

# ---------- _process 重写（时间倍速 + 建筑产出 + 任务） ----------
proc = '''func _process(delta: float) -> void:
	if phase == "over":
		return

	var dt := delta * time_scale
	phase_t -= dt
	if phase_t <= 0.0 and time_scale > 0.0:
		if phase == "day":
			_set_phase("night")
		else:
			day += 1
			_set_phase("day")
			scrap += 6
			food += 4
			_save_game()
			_toast("第 %d 天到来，补给 +6 废料 +4 食物" % day)

	if fingers.size() == 1 and not dragging:
		touch_time += delta

	# 建筑产出（工人持续作业）
	for b in buildings:
		if b["workers"] <= 0 or b["stock"] <= 0.0:
			continue
		var mult := 0.8 if int(b["prio"]) == 0 else (1.0 if int(b["prio"]) == 1 else 1.5)
		var rate: float = 0.85 * mult * float(b["workers"])
		var take: float = min(float(b["stock"]), rate * dt)
		b["stock"] -= take
		if b["kind"] == "food":
			food += int(take)
		elif b["kind"] == "ammo":
			ammo += int(take)
		elif b["kind"] == "med":
			med += int(take)
		else:
			scrap += int(take)
		b["_acc"] = float(b.get("_acc", 0.0)) + take
		if b["stock"] <= 0.0:
			b["workers"] = 0
			b["node"].get_children()  # noop keep
			_toast("这栋楼被搬空了")

	_zombies_tick(dt)
	_towers_tick(dt)
	_survivors_tick(dt, delta)
	if groan_cd > 0.0:
		groan_cd -= delta

	if toast_t > 0.0:
		toast_t -= delta
		lbl_tip.modulate = Color(1, 1, 1, clamp(toast_t / 0.8, 0.0, 1.0))

	_update_ui()
	_update_tasks()
	if not focus_bld.is_empty():
		_refresh_bld_panel()


'''
cut('func _process(delta: float) -> void:', 'func _zombies_tick(delta: float) -> void:', proc)

# 医疗资源
s = s.replace('''var ammo := 30''', '''var ammo := 30
var med := 6''')

# ---------- 幸存者：工作/移动 ----------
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
	s.set_meta("cd", 0.0)
	s.set_meta("home", pos)
	survivors.append(s)
	var si := 0
	for i in range(3):
		if squads[i].size() < squads[si].size():
			si = i
	squads[si].append(s)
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


func _assign_worker(b: Dictionary) -> bool:
	if b["stock"] <= 0.0:
		_toast("这栋楼已经被搬空")
		return false
	var u := _nearest_unit(b["pos"], 200.0)
	# 优先未分配的人
	var pick: Node3D = null
	for cand in survivors:
		if is_instance_valid(cand) and cand.get_meta("bld", {}).is_empty():
			pick = cand
			break
	if pick == null:
		_toast("没有空闲的人了，先召回或招募")
		return false
	pick.set_meta("bld", b)
	pick.set_meta("state", "goto")
	var rad: float = float(b["rad"]) + 1.4
	pick.set_meta("dest", Vector3(b["pos"].x + rng.randf_range(-rad, rad), 0, b["pos"].z + rng.randf_range(-rad, rad)))
	b["workers"] = int(b["workers"]) + 1
	return true


func _release_worker(b: Dictionary) -> void:
	if b["workers"] <= 0:
		return
	b["workers"] = int(b["workers"]) - 1
	for u in survivors:
		if is_instance_valid(u) and not u.get_meta("bld", {}).is_empty():
			var ub: Dictionary = u.get_meta("bld")
			if ub == b:
				u.set_meta("bld", {})
				u.set_meta("state", "return")
				u.set_meta("dest", u.get_meta("home", Vector3.ZERO))
				return


func _survivors_tick(delta: float, raw: float) -> void:
	var lost: Array = []
	for s in survivors:
		if not is_instance_valid(s):
			lost.append(s)
			continue
		var hp: float = float(s.get_meta("hp", UNIT_HP))
		if hp <= 0.0:
			_damage_effect(s.position)
			_toast("一名幸存者倒下了")
			var wb: Dictionary = s.get_meta("bld", {})
			if not wb.is_empty() and int(wb.get("workers", 0)) > 0:
				wb["workers"] = int(wb["workers"]) - 1
			s.queue_free()
			lost.append(s)
			continue
		var st: String = s.get_meta("state", "idle")
		var dest: Vector3 = s.get_meta("dest", s.position) as Vector3
		if st == "goto" or st == "move" or st == "return":
			var dv := Vector3(dest.x - s.position.x, 0, dest.z - s.position.z)
			if dv.length() > 0.4:
				s.position += dv.normalized() * UNIT_SPEED * delta
				var dirv := dv.normalized()
				s.rotation.y = atan2(dirv.x, dirv.z)
			else:
				if st == "goto":
					var bd2: Dictionary = s.get_meta("bld", {})
					if bd2.is_empty():
						s.set_meta("state", "idle")
					else:
						s.set_meta("state", "work")
				else:
					s.set_meta("state", "idle")
		elif st == "work":
			# 站在岗位上，自动瞄准身边丧尸
			pass
		# 自动开火
		var cd: float = float(s.get_meta("cd", 0.0)) - delta
		if cd <= 0.0:
			cd = 0.0
			if ammo > 0:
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
		for q in squads:
			if q.has(s):
				q.erase(s)


'''
cut('func _spawn_unit(pos: Vector3) -> Node3D:', 'func _nearest_zombie(', surv)

# 删掉重复的旧 _survivors_tick
i = s.index('func _survivors_tick(delta: float) -> void:')
j = s.index('# ---------------------------------------------------------------- 特效')
s = s[:i] + '\n' + s[j:]

# ---------- 点击建筑：打开面板 ----------
s = s.replace('''	var b := _building_at(w)
	if not b.is_empty():
		if selected_units.is_empty():
			_toast("先点幸存者选中，再点建筑派他搜刮")
		else:
			_order_scavenge(b)
		return''',
'''	var b := _building_at(w)
	if not b.is_empty():
		_open_bld(b)
		return''')

open(p, 'w', encoding='utf-8').write(s)
print('v4 logic patched')
