extends Control

var main_ref = null

func _ready() -> void:
	set_process(true)
	gui_input.connect(_on_gui)

func _on_gui(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch and ev.pressed:
		var s2: Vector2 = size
		var ctr2: Vector2 = s2 * 0.5
		var half2: float = 1100.0
		var sc2: float = (min(s2.x, s2.y) * 0.5 - 4.0) / half2
		var wx: float = (ev.position.x - ctr2.x) / sc2
		var wz: float = (ev.position.y - ctr2.y) / sc2
		main_ref._start_cam_fly(Vector3(wx, 0.0, wz))

func _process(_delta: float) -> void:
	queue_redraw()

func _w2v(w: Vector3, half: float, ctr: Vector2, sc: float) -> Vector2:
	return Vector2(ctr.x + w.x * sc, ctr.y + w.z * sc)

func _draw() -> void:
	var s: Vector2 = size
	var ctr: Vector2 = s * 0.5
	var half: float = 1100.0
	var sc: float = (min(s.x, s.y) * 0.5 - 4.0) / half
	# 《无感染区》2D 地图配色：深青黑底 + 白色虚线边界
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.030, 0.066, 0.076, 0.92), true)
	var bc := Color(0.86, 0.93, 0.92, 0.55)
	draw_dashed_line(Vector2(2, 2), Vector2(s.x - 2, 2), bc, 1.0, 7.0)
	draw_dashed_line(Vector2(2, s.y - 2), Vector2(s.x - 2, s.y - 2), bc, 1.0, 7.0)
	draw_dashed_line(Vector2(2, 2), Vector2(2, s.y - 2), bc, 1.0, 7.0)
	draw_dashed_line(Vector2(s.x - 2, 2), Vector2(s.x - 2, s.y - 2), bc, 1.0, 7.0)
	if main_ref == null:
		return
	# 建筑
	for b in main_ref.buildings:
		var v: Vector2 = _w2v(b["pos"], half, ctr, sc)
		var r: float = max(1.8, float(b["rad"]) * sc)
		var brole: String = str(b.get("role", ""))
		var col := Color(0.30, 0.58, 0.46, 0.9) if brole != "" else Color(0.34, 0.40, 0.41, 0.85)
		if bool(b.get("breached", false)):
			col = Color(0.72, 0.26, 0.22, 0.9)
		draw_rect(Rect2(v.x - r, v.y - r, r * 2.0, r * 2.0), col, true)
	# 墙
	for st in main_ref.structures:
		var kind: String = str(st["type"])
		var v2: Vector2 = _w2v(st["node"].position, half, ctr, sc)
		if kind == "gate" or kind == "gate_fort":
			draw_circle(v2, 2.0, Color(0.9, 0.7, 0.3))
		elif main_ref._is_wall_like(kind):
			draw_circle(v2, 2.0, Color(0.9, 0.85, 0.4))
		else:
			draw_circle(v2, 2.0, Color(0.5, 0.7, 0.9))
	# 塔
	for t in main_ref.towers:
		var v3: Vector2 = _w2v(t["node"].position, half, ctr, sc)
		draw_circle(v3, 2.4, Color(0.95, 0.6, 0.3))
	# 丧尸
	for z in main_ref.zombies:
		if not is_instance_valid(z["n"]):
			continue
		var v4: Vector2 = _w2v(z["n"].position, half, ctr, sc)
		draw_circle(v4, 2.0, Color(0.95, 0.25, 0.25))
	# 车辆
	for v in main_ref.vehicles:
		var vv: Vector2 = _w2v(v["node"].position, half, ctr, sc)
		draw_circle(vv, 2.6, Color(0.4, 0.6, 0.95))
	# 警犬
	for dg in main_ref.dogs:
		if is_instance_valid(dg["node"]):
			var dd: Vector2 = _w2v(dg["node"].position, half, ctr, sc)
			draw_circle(dd, 1.8, Color(0.95, 0.95, 0.95))
	# 幸存者
	for u in main_ref.survivors:
		if not is_instance_valid(u):
			continue
		var v5: Vector2 = _w2v(u.position, half, ctr, sc)
		draw_circle(v5, 2.2, Color(0.4, 0.95, 0.5))
	# 总部
	if not main_ref.hq_bld.is_empty():
		var v6: Vector2 = _w2v(main_ref.camp_pos, half, ctr, sc)
		draw_circle(v6, 3.2, Color(1.0, 0.82, 0.3))
	# 当前视野标记
	var mc: Vector2 = _w2v(main_ref.cam_target, half, ctr, sc)
	var vr: float = main_ref.cam_dist * sc
	draw_rect(Rect2(mc.x - vr, mc.y - vr * 0.7, vr * 2.0, vr * 1.4), Color(0.95, 0.95, 0.8, 0.9), false, 1.5)
