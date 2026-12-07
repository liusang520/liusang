p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()
T = '\t'

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------- 点击优先级：有队伍选中时优先移动/进楼 ----------
R('''	var st3: Variant = _structure_at(w, 3.4)
	if st3 != null:
		_open_struct(st3)
		return
	var tw3: Variant = _tower_at(w, 3.6)
	if tw3 != null:
		_open_tower(tw3)
		return
	var b := _building_at(w)
	if not b.is_empty():
		if not selected_units.is_empty():
			_squad_enter(b)
		else:
			_open_bld(b)
		return
	if not selected_units.is_empty():
		_order_move(w)
	else:
		_toast("点幸存者选中 · 点地面移动 · 点建筑搜刮")''','''	if not selected_units.is_empty():
		var bb := _building_at(w, 1.0)
		if not bb.is_empty():
			_squad_enter(bb)
			return
		_order_move(w)
		return
	var st3: Variant = _structure_at(w, 3.4)
	if st3 != null:
		_open_struct(st3)
		return
	var tw3: Variant = _tower_at(w, 3.6)
	if tw3 != null:
		_open_tower(tw3)
		return
	var b := _building_at(w)
	if not b.is_empty():
		_open_bld(b)
		return
	_toast("点幸存者选中 · 点建筑搜刮 · 点地面移动")''')

# ---------- 集结点收紧，落点更准 ----------
R(T+T+'var p := Vector3(w.x + cos(a) * 1.4, 0, w.z + sin(a) * 1.4)',
  T+T+'var p := Vector3(w.x + cos(a) * 0.9, 0, w.z + sin(a) * 0.9)')

# ---------- 单位移动时绕楼、贴着墙滑 ----------
R(T+T+'elif dist > 0.05:\n'+T*3+'var dir := to.normalized()\n'+T*3+'var np: Vector3 = n.position + dir * z["sp"] * delta\n'+T*3+'np = _avoid_buildings(np)',
  T+T+'elif dist > 0.05:\n'+T*3+'var dir := to.normalized()\n'+T*3+'var np: Vector3 = n.position + dir * z["sp"] * delta\n'+T*3+'np = _avoid_buildings(np)')

# ---------- 幸存者位移：绕楼 + 贴墙滑 ----------
R(T+T*3+'s.position += dv.normalized() * UNIT_SPEED * delta',
  T+T*3+'var npv: Vector3 = s.position + dv.normalized() * UNIT_SPEED * delta\n'
  +T+T*3+'if st == "move":\n'+T+T*4+'npv = _avoid_buildings(npv)\n'+T+T*4+'npv = _slide_walls(npv, 0.7)\n'
  +T+T*3+'s.position = npv')

# ---------- 墙体滑动/阻挡 ----------
R('func _avoid_buildings(p: Vector3) -> Vector3:',
'''func _slide_walls(pos: Vector3, r: float) -> Vector3:
	var p := pos
	for st in structures:
		if st["type"] != "wall":
			continue
		var sn: Node3D = st["node"]
		if not is_instance_valid(sn):
			continue
		var rel := Vector3(p.x - sn.position.x, 0, p.z - sn.position.z)
		rel = rel.rotated(Vector3.UP, -sn.rotation.y)
		var cx := clampf(rel.x, -3.2, 3.2)
		var cz := clampf(rel.z, -0.45, 0.45)
		var dx := rel.x - cx
		var dz := rel.z - cz
		var dl := sqrt(dx * dx + dz * dz)
		if dl < r:
			if dl < 0.001:
				dz = 1.0
				dl = 1.0
			var push := (r - dl)
			rel.z += dz / dl * push
			rel.x += dx / dl * push
			var back := rel.rotated(Vector3.UP, sn.rotation.y)
			p.x = sn.position.x + back.x
			p.z = sn.position.z + back.z
	return p


func _avoid_buildings(p: Vector3) -> Vector3:''')

# 楼体碰撞半径略放大，防贴脸穿模
R(T*2+'if dl < rad and dl > 0.001:\n'+T*3+'p.x = bp.x + dx / dl * rad\n'+T*3+'p.z = bp.z + dz / dl * rad',
  T*2+'if dl < rad + 0.45 and dl > 0.001:\n'+T*3+'p.x = bp.x + dx / dl * (rad + 0.45)\n'+T*3+'p.z = bp.z + dz / dl * (rad + 0.45)')

# ---------- 丧尸提前停在墙前啃 ----------
R(T+T+'var wall: Variant = _wall_near(n.position, 2.4)', T+T+'var wall: Variant = _wall_near(n.position, 3.0)')

# ---------- 音效/音乐音量接设置 ----------
R(T+'bgm.volume_db = -14.0', T+'bgm.volume_db = -14.0 + bgm_vol_db')
R(T+T*2+'p.volume_db = vol', T+T*2+'p.volume_db = vol + sfx_vol_db')

# ---------- 暂停按钮走暂停菜单 ----------
R('func _set_speed(v: float) -> void:\n'+T+'time_scale = v',
  'func _set_speed(v: float) -> void:\n'+T+'if v == 0.0:\n'+T*2+'_open_pause()\n'+T*2+'return\n'+T+'time_scale = v')

open(p, 'w', encoding='utf-8').write(s)
print('move patch ok')
