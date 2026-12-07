p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()
T = '\t'

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------- 3. 替换 _start_build / _place_selected，并加入预览 ----------
old_start = s.index('func _start_build(kind: String) -> void:')
old_end = s.index('func _make_structure(kind: String, x: float, z: float) -> void:')
new_block = '''func _start_build(kind: String) -> void:
	var d: Dictionary = BUILD_DEFS[kind]
	if int(d["scrap"]) > scrap:
		_toast("%s需要 %d 废料，不够" % [d["name"], int(d["scrap"])])
		return
	if int(d["wood"]) > wood:
		_toast("%s需要 %d 木料，不够" % [d["name"], int(d["wood"])])
		return
	build_choice = kind
	build_rot = 0.0
	build_mode = true
	build_palette.visible = false
	_ghost_ensure()
	_ghost_at(cam_target)
	_toast("拖到位置松手即建 · 再按建造可换项")


func _ghost_ensure() -> void:
	if ghost != null and is_instance_valid(ghost):
		return
	ghost = MeshInstance3D.new()
	var bm := BoxMesh.new()
	ghost.mesh = bm
	var gm := StandardMaterial3D.new()
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(0.4, 1.0, 0.55, 0.45)
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.material_override = gm
	world_root.add_child(ghost)
	ghost_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.9
	tm.outer_radius = 3.05
	tm.rings = 32
	ghost_ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(0.4, 1.0, 0.55, 0.7)
	ghost_ring.material_override = rm
	ghost_ring.rotation_degrees = Vector3(90, 0, 0)
	ghost.add_child(ghost_ring)


func _ghost_at(w: Vector3) -> void:
	if not build_mode or build_choice == "":
		if ghost != null:
			ghost.visible = false
		return
	_ghost_ensure()
	var p := Vector3(snappedf(w.x, 1.0), 0.12, snappedf(w.z, 1.0))
	ghost.visible = true
	ghost.position = p
	ghost.rotation.y = build_rot
	var sz: Vector2 = GHOST_SIZES.get(build_choice, Vector2(4, 4))
	var bm2: BoxMesh = ghost.mesh as BoxMesh
	bm2.size = Vector3(sz.x, 0.25, sz.y)
	var d: Dictionary = BUILD_DEFS[build_choice]
	var cost_scrap := int(d["scrap"])
	var cost_wood := int(d["wood"])
	ghost_ok = _can_place(p)
	var col := Color(0.35, 1.0, 0.5, 0.45) if ghost_ok else Color(1.0, 0.35, 0.3, 0.45)
	var gm: StandardMaterial3D = ghost.material_override
	gm.albedo_color = col
	var rm2: StandardMaterial3D = ghost_ring.material_override
	rm2.albedo_color = Color(col.r, col.g, col.b, 0.85)
	ghost_ring.visible = build_choice == "tower"


func _can_place(p: Vector3) -> bool:
	if Vector2(p.x, p.z).length() > 34.0:
		return false
	for t in towers:
		if t["node"].position.distance_to(p) < 4.5:
			return false
	for st in structures:
		if st["node"].position.distance_to(p) < 4.2:
			return false
	for b in buildings:
		var rad: float = float(b["rad"])
		if Vector2(b["pos"].x - p.x, b["pos"].z - p.z).length() < rad + 1.0:
			return false
	var d: Dictionary = BUILD_DEFS[build_choice]
	if int(d["scrap"]) > scrap or int(d["wood"]) > wood:
		return false
	return true


func _place_selected(w: Vector3) -> void:
	if build_choice == "":
		build_mode = false
		if ghost != null:
			ghost.visible = false
		return
	var p := Vector3(snappedf(w.x, 1.0), 0, snappedf(w.z, 1.0))
	var d: Dictionary = BUILD_DEFS[build_choice]
	if Vector2(p.x, p.z).length() > 34.0:
		_toast("超出营地范围（34 米内），往回收一点")
		return
	if not _can_place(p):
		if int(d["scrap"]) > scrap or int(d["wood"]) > wood:
			_toast("资源不够：%s要 %d 废料 %d 木料" % [d["name"], int(d["scrap"]), int(d["wood"])])
		else:
			_toast("这个位置放不下，挪一挪")
		return
	scrap -= int(d["scrap"])
	wood -= int(d["wood"])
	var kind := build_choice
	_make_structure(kind, p.x, p.z, build_rot)
	_ghost_at(p)
	_play_sfx(SFX_BUILD, -8.0)
	_save_game()
	if int(d["scrap"]) > scrap or int(d["wood"]) > wood:
		_toast("%s建好，资源不够继续了" % d["name"])
		build_mode = false
		build_choice = ""
		if ghost != null:
			ghost.visible = false
		_update_ui()
	else:
		_toast("%s建好，继续拖放（右下角取消）" % d["name"])


'''
s = s[:old_start] + new_block + s[old_end:]
open(p, 'w', encoding='utf-8').write(s)
print('v8 build core ok')
