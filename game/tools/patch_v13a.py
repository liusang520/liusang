p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()
T = '\t'

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------- 变量 ----------
R('var pick_marks: Array = []', '''var pick_marks: Array = []
# ---------- 网格寻路 ----------
var nav_block := {}
var nav_cell := 2.0
var nav_n := 42
var nav_dirty := true''')

# ---------- 寻路核心 ----------
R('func _node_top(n: Node) -> float:', '''func _nav_wc(pos: Vector3) -> Vector2i:
	var half := nav_n * nav_cell * 0.5
	return Vector2i(int(floor((pos.x + half) / nav_cell)), int(floor((pos.z + half) / nav_cell)))


func _nav_cw(c: Vector2i) -> Vector3:
	var half := nav_n * nav_cell * 0.5
	return Vector3(-half + (float(c.x) + 0.5) * nav_cell, 0.0, -half + (float(c.y) + 0.5) * nav_cell)


func _nav_b(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= nav_n or c.y >= nav_n:
		return true
	return nav_block.has(c)


func _nav_rebuild() -> void:
	nav_block.clear()
	# 建筑占位
	for b in buildings:
		var bp: Vector3 = b["pos"]
		var rad: float = float(b["rad"])
		var steps := int(ceil(rad / nav_cell)) + 1
		for ix in range(-steps, steps + 1):
			for iz in range(-steps, steps + 1):
				var w := bp + Vector3((float(ix) + 0.5) * nav_cell, 0, (float(iz) + 0.5) * nav_cell)
				if Vector2(w.x - bp.x, w.z - bp.z).length() <= rad + 0.4:
					nav_block[_nav_wc(w)] = true
	# 墙占位（门可通行）
	for st in structures:
		var kind := str(st["type"])
		if not _is_wall_like(kind):
			continue
		if kind == "gate" or kind == "gate_fort":
			continue
		var sn: Node3D = st["node"]
		for lx in range(-3, 4):
			var local := Vector3(float(lx) * nav_cell, 0, 0)
			var w := sn.global_transform * local
			nav_block[_nav_wc(w)] = true
	nav_dirty = false


func _nav_astar(start: Vector2i, goal: Vector2i) -> Array:
	if start == goal:
		return [start]
	var open := [start]
	var came := {}
	var g := {start: 0.0}
	var f := {start: float((start - goal).length())}
	var guard := 0
	while open.size() > 0 and guard < 4000:
		guard += 1
		var cur: Vector2i = open[0]
		var curf: float = f[cur]
		for c in open:
			if float(f[c]) < curf:
				cur = c
				curf = float(f[c])
		if cur == goal:
			var out := [goal]
			var cc: Vector2i = goal
			while came.has(cc):
				cc = came[cc]
				out.append(cc)
			out.reverse()
			return out
		open.erase(cur)
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var nb := cur + Vector2i(dx, dz)
				if _nav_b(nb):
					continue
				if dx != 0 and dz != 0:
					if _nav_b(cur + Vector2i(dx, 0)) or _nav_b(cur + Vector2i(0, dz)):
						continue
				var step := 1.414 if dx != 0 and dz != 0 else 1.0
				var ng: float = float(g[cur]) + step
				if ng < float(g.get(nb, 9999.0)):
					came[nb] = cur
					g[nb] = ng
					f[nb] = ng + float((nb - goal).length())
					if not open.has(nb):
						open.append(nb)
	return []


func _nav_path(start: Vector3, goal: Vector3) -> Array:
	if nav_dirty:
		_nav_rebuild()
	var cs := _nav_wc(start)
	var cg := _nav_wc(goal)
	if _nav_b(cs):
		# 起点被占，找最近可行格
		var best: Vector2i = cs
		var bd := 99
		for r in range(1, 6):
			for dx in range(-r, r + 1):
				for dz in range(-r, r + 1):
					var c := cs + Vector2i(dx, dz)
					if not _nav_b(c) and abs(dx) + abs(dz) < bd:
						best = c
						bd = abs(dx) + abs(dz)
		cs = best
	if _nav_b(cg):
		var bestg: Vector2i = cg
		var bd2 := 99
		for r in range(1, 6):
			for dx in range(-r, r + 1):
				for dz in range(-r, r + 1):
					var c := cg + Vector2i(dx, dz)
					if not _nav_b(c) and abs(dx) + abs(dz) < bd2:
						bestg = c
						bd2 = abs(dx) + abs(dz)
		cg = bestg
	var cells := _nav_astar(cs, cg)
	var out: Array = []
	for c in cells:
		out.append(_nav_cw(c))
	out.append(Vector3(goal.x, 0, goal.z))
	if out.size() > 1:
		out.pop_front()
	return out


func _node_top(n: Node) -> float:''')

# ---------- 幸存者：移动改走路径 ----------
R('''		var p := Vector3(w.x + cos(a) * 0.9, 0, w.z + sin(a) * 0.9)
		u.set_meta("dest", p)
		u.set_meta("bld", {})
		u.set_meta("state", "move")
		k += 1''','''		var p := Vector3(w.x + cos(a) * 0.9, 0, w.z + sin(a) * 0.9)
		u.set_meta("dest", p)
		u.set_meta("bld", {})
		u.set_meta("path", _nav_path(u.position, p))
		u.set_meta("pidx", 0)
		u.set_meta("state", "move")
		k += 1''')

R('''		if st == "goto" or st == "move" or st == "return":
			var dv := Vector3(dest.x - s.position.x, 0, dest.z - s.position.z)
			var arrive := 1.2 if st == "move" else 0.4
			if dv.length() > arrive:
				var npv: Vector3 = s.position + dv.normalized() * UNIT_SPEED * delta
				if st == "move":
					npv = _avoid_buildings(npv)
					npv = _slide_walls(npv, 0.7)
				s.position = npv
				var dirv := dv.normalized()
				s.rotation.y = atan2(dirv.x, dirv.z)''','''		if st == "goto" or st == "move" or st == "return":
			var aim2: Vector3 = dest
			if st == "move":
				var path: Array = s.get_meta("path", [])
				var pidx: int = int(s.get_meta("pidx", 0))
				if path.size() > 0 and pidx < path.size():
					aim2 = path[pidx]
					if Vector2(aim2.x - s.position.x, aim2.z - s.position.z).length() <= 0.8:
						s.set_meta("pidx", pidx + 1)
						aim2 = dest if pidx + 1 >= path.size() else path[pidx + 1]
			var dv := Vector3(aim2.x - s.position.x, 0, aim2.z - s.position.z)
			var arrive := 1.2 if st == "move" else 0.4
			var final_dest: bool = st != "move" or (Vector2(dest.x - s.position.x, dest.z - s.position.z).length() <= arrive)
			if not final_dest:
				var npv: Vector3 = s.position + dv.normalized() * UNIT_SPEED * delta
				if st == "move":
					npv = _avoid_buildings(npv)
					npv = _slide_walls(npv, 0.7)
				s.position = npv
				var dirv := dv.normalized()
				s.rotation.y = atan2(dirv.x, dirv.z)''')

# ---------- 丧尸：周期性寻路 ----------
R('''		elif dist > 0.05:
			var dir := to.normalized()
			var np: Vector3 = n.position + dir * z["sp"] * delta
			np = _avoid_buildings(np)
			np.y = abs(sin(z["sp"] * 6.0 + np.x)) * 0.12
			n.position = np
			n.rotation.y = atan2(dir.x, dir.z)
			n.rotation.z = sin(Time.get_ticks_msec() * 0.008 + float(n.position.x)) * 0.07''','''		elif dist > 0.05:
			var nrep: float = float(z.get("nrep", 0.0)) - delta
			if nrep <= 0.0:
				z["npath"] = _nav_path(n.position, aim)
				z["npidx"] = 0
				z["nrep"] = 1.1 + rng.randf() * 0.6
				nrep = float(z["nrep"])
			var zaim: Vector3 = aim
			var zpath: Array = z.get("npath", [])
			var zpidx: int = int(z.get("npidx", 0))
			if zpath.size() > 0 and zpidx < zpath.size():
				zaim = zpath[zpidx]
				if Vector2(zaim.x - n.position.x, zaim.z - n.position.z).length() <= 0.7:
					z["npidx"] = zpidx + 1
					zaim = aim if zpidx + 1 >= zpath.size() else zpath[zpidx + 1]
			var dir := Vector3(zaim.x - n.position.x, 0, zaim.z - n.position.z).normalized()
			var np: Vector3 = n.position + dir * z["sp"] * delta
			np = _avoid_buildings(np)
			np.y = abs(sin(z["sp"] * 6.0 + np.x)) * 0.12
			n.position = np
			n.rotation.y = atan2(dir.x, dir.z)
			n.rotation.z = sin(Time.get_ticks_msec() * 0.008 + float(n.position.x)) * 0.07''')

# ---------- 结构变化时标记网格失效 ----------
R('''func _mark_site(t: Dictionary) -> void:''','''func _nav_invalidate() -> void:
	nav_dirty = true


func _mark_site(t: Dictionary) -> void:''')
for anchor in [
    'func _site_force_complete(t: Dictionary) -> void:',
    'func _finish_demo(b: Dictionary) -> void:',
    'func _break_wall(st: Dictionary) -> void:',
    'func _destroy_tower(t: Dictionary) -> void:',
]:
    R(anchor, anchor + '\n\tnav_dirty = true')

open(p, 'w', encoding='utf-8').write(s)
print('v13a ok')
