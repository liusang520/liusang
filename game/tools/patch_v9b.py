p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()
T = '\t'

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------- 结构数据：派工人/血量 ----------
R(T*2+'structures.append({"node": n, "type": "gate", "hp": 1600.0, "max": 1600.0})',
  T*2+'structures.append({"node": n, "type": "gate", "hp": 1600.0, "max": 1600.0, "workers": 0})')
R(T+'structures.append({"node": n, "type": kind, "hp": st_hp, "max": st_hp})',
  T+'structures.append({"node": n, "type": kind, "hp": st_hp, "max": st_hp, "workers": 0})')

# ---------- 点击命中：结构/哨塔优先 ----------
R('''	var b := _building_at(w)
	if not b.is_empty():''','''	var st3: Variant = _structure_at(w, 3.4)
	if st3 != null:
		_open_struct(st3)
		return
	var tw3: Variant = _tower_at(w, 3.6)
	if tw3 != null:
		_open_tower(tw3)
		return
	var b := _building_at(w)
	if not b.is_empty():''')

# ---------- 工人到位：走“goto”到结构后转工作 ----------
R(T*5+'if bd2.is_empty():\n'+T*6+'s.set_meta("state", "idle")\n'+T*5+'else:',
  T*5+'var sd2: Dictionary = s.get_meta("st", {})\n'
  +T*5+'if not sd2.is_empty():\n'+T*6+'s.set_meta("state", "work")\n'
  +T*5+'elif bd2.is_empty():\n'+T*6+'s.set_meta("state", "idle")\n'+T*5+'else:')

# ---------- 面板逻辑 ----------
R('func _open_bld(b: Dictionary) -> void:',
'''func _structure_at(w: Vector3, max_d: float) -> Variant:
	for st in structures:
		var sn: Node3D = st["node"]
		if not is_instance_valid(sn):
			continue
		var dim := Vector2(sn.position.x - w.x, sn.position.z - w.z).length()
		var reach := max_d
		if st["type"] == "farm":
			reach = 4.6
		if dim < reach:
			return st
	return null


func _tower_at(w: Vector3, max_d: float) -> Variant:
	for t in towers:
		var tn: Node3D = t["node"]
		if not is_instance_valid(tn):
			continue
		if Vector2(tn.position.x - w.x, tn.position.z - w.z).length() < max_d:
			return t
	return null


func _open_struct(st: Dictionary) -> void:
	focus_struct = st
	focus_tower = {}
	_close_bld()
	st_panel.visible = true
	_refresh_struct_panel()


func _open_tower(t: Dictionary) -> void:
	focus_tower = t
	focus_struct = {}
	_close_bld()
	st_panel.visible = true
	_refresh_struct_panel()


func _close_struct() -> void:
	focus_struct = {}
	focus_tower = {}
	st_panel.visible = false


func _struct_free_worker() -> Variant:
	for u in survivors:
		if not is_instance_valid(u):
			continue
		if bool(u.get_meta("inside", false)):
			continue
		var bb: Dictionary = u.get_meta("bld", {})
		var ss: Dictionary = u.get_meta("st", {})
		if bb.is_empty() and ss.is_empty() and str(u.get_meta("state", "")) != "work":
			return u
	return null


func _refresh_struct_panel() -> void:
	if focus_tower.is_empty() and focus_struct.is_empty():
		st_panel.visible = false
		return
	st_panel.visible = true
	var tower := not focus_tower.is_empty()
	var t: Dictionary = focus_tower if tower else focus_struct
	var kind := "tower" if tower else str(focus_struct["type"])
	var names := {"tower": "哨塔", "wall": "围墙", "gate": "大门", "farm": "农场", "depot": "仓库", "lab": "研究台"}
	st_title.text = str(names.get(kind, "建筑"))
	var hp: float = float(t.get("hp", 0.0))
	var mx: float = float(t.get("max", 1.0))
	var crew := int(t.get("crew", 0)) if tower else int(t.get("workers", 0))
	st_crew.text = ("守卫 %d 人 · 火力 ×%.2f" % [crew, 1.0 + 0.22 * crew]) if tower else ("工人 %d 人" % crew)
	st_info.text = "耐久 %d / %d" % [int(hp), int(mx)]
	if tower:
		var rng2 := float(t.get("range", 20.0))
		var wname := "手枪" if int(t.get("weapon", 0)) == 0 else "步枪"
		st_info.text += "  ·  射程 %d m  ·  %s  ·  越墙射击" % [int(rng2), wname]
	elif kind == "farm":
		st_info.text += "  ·  日产 %d 食物" % (3 + 2 * crew)
	elif kind == "depot":
		st_info.text += "  ·  日产 %d 废料 %d 木料" % [2 + crew, 1 + crew]
	elif kind == "lab":
		st_info.text += "  ·  日产 %d 研究点" % int(1.5 + 1.5 * crew)
	else:
		st_info.text += "  ·  挡路就好，别指望它挡住一辈子"
	st_row_worker.visible = not tower and kind != "wall" and kind != "gate"
	st_btn_weapon.visible = tower
	st_btn_convert.visible = not tower and kind != "farm"
	st_btn_convert.text = "改仓库" if kind == "depot" else "改农田"
	st_btn_repair.visible = hp < mx
	st_btn_demolish.visible = true


func _struct_add_worker() -> void:
	if focus_tower.is_empty() and focus_struct.is_empty():
		return
	var tower := not focus_tower.is_empty()
	if tower:
		var t: Dictionary = focus_tower
		if int(t["crew"]) >= 4:
			_toast("这座塔最多 4 名守卫")
			return
		var u2: Variant = _struct_free_worker()
		if u2 == null:
			_toast("没有空闲人手，先撤回其他人")
			return
		var uu: Node3D = u2
		uu.set_meta("st", {})
		uu.set_meta("state", "work")
		uu.set_meta("dest", t["node"].position + Vector3(1.6, 0, 0))
		uu.position = t["node"].position + Vector3(1.6, 0, 0)
		uu.set_meta("towerg", true)
		t["crew"] = int(t["crew"]) + 1
		_toast("守卫 +1，塔火力 ×%.2f" % (1.0 + 0.22 * int(t["crew"])))
		_refresh_struct_panel()
		return
	var stx: Dictionary = focus_struct
	if int(stx.get("workers", 0)) >= 3:
		_toast("这一处最多 3 个工人")
		return
	var uv: Variant = _struct_free_worker()
	if uv == null:
		_toast("没有空闲人手")
		return
	var u3: Node3D = uv
	u3.set_meta("st", stx)
	u3.set_meta("state", "goto")
	var sn: Node3D = stx["node"]
	u3.set_meta("dest", sn.position + Vector3(2.4, 0, 2.4))
	stx["workers"] = int(stx["workers"]) + 1
	_refresh_struct_panel()


func _struct_remove_worker() -> void:
	if focus_tower.is_empty() and focus_struct.is_empty():
		return
	var tower := not focus_tower.is_empty()
	var t: Dictionary = focus_tower if tower else focus_struct
	var cnt := int(t.get("crew", 0)) if tower else int(t.get("workers", 0))
	if cnt <= 0:
		_toast("这里没人")
		return
	for u in survivors:
		if not is_instance_valid(u):
			continue
		var ss: Dictionary = u.get_meta("st", {})
		if tower:
			if bool(u.get_meta("towerg", false)) and int(u.get_meta("tslot", -1)) == 0:
				u.set_meta("towerg", false)
				u.set_meta("state", "idle")
				t["crew"] = cnt - 1
				_refresh_struct_panel()
				return
		elif ss == t:
			u.set_meta("st", {})
			u.set_meta("state", "idle")
			t["workers"] = cnt - 1
			_refresh_struct_panel()
			return
	if tower:
		t["crew"] = 0
	else:
		t["workers"] = 0
	_refresh_struct_panel()


func _struct_clear_workers() -> void:
	if focus_tower.is_empty() and focus_struct.is_empty():
		return
	var tower := not focus_tower.is_empty()
	var t: Dictionary = focus_tower if tower else focus_struct
	for u in survivors:
		if not is_instance_valid(u):
			continue
		if tower:
			if bool(u.get_meta("towerg", false)):
				u.set_meta("towerg", false)
				u.set_meta("state", "idle")
		elif u.get_meta("st", {}) == t:
			u.set_meta("st", {})
			u.set_meta("state", "idle")
	if tower:
		t["crew"] = 0
	else:
		t["workers"] = 0
	_refresh_struct_panel()


func _struct_weapon() -> void:
	if focus_tower.is_empty():
		return
	var t: Dictionary = focus_tower
	if int(t["crew"]) <= 0:
		_toast("先派人上塔，再配武器")
		return
	if ammo < 6:
		_toast("弹药不够换步枪（要 6 发）")
		return
	t["weapon"] = 1 - int(t["weapon"])
	if int(t["weapon"]) == 1:
		t["range"] = 30.0
		t["dmg"] = 8.0
		ammo -= 6
		_toast("换装步枪：射程 30 米，威力更高")
	else:
		t["range"] = 24.0
		t["dmg"] = 5.0
		_toast("换回手枪")
	_refresh_struct_panel()
	_save_game()


func _struct_repair() -> void:
	if focus_tower.is_empty() and focus_struct.is_empty():
		return
	var t: Dictionary = focus_tower if not focus_tower.is_empty() else focus_struct
	var mx: float = float(t.get("max", 1.0))
	if float(t.get("hp", 0.0)) >= mx:
		_toast("是完好的")
		return
	var cost := int(max(6.0, mx * 0.02))
	if scrap < cost:
		_toast("维修要 %d 废料" % cost)
		return
	scrap -= cost
	t["hp"] = mx
	_toast("修好了 · -%d 废料" % cost)
	_play_sfx(SFX_BUILD, -8.0)
	_refresh_struct_panel()
	_save_game()
	_update_ui()


func _struct_demolish() -> void:
	if focus_tower.is_empty() and focus_struct.is_empty():
		return
	var tower := not focus_tower.is_empty()
	var t: Dictionary = focus_tower if tower else focus_struct
	var n: Node3D = t["node"]
	if not is_instance_valid(n):
		return
	n.queue_free()
	if tower:
		towers.erase(t)
		for u in survivors:
			if is_instance_valid(u) and bool(u.get_meta("towerg", false)):
				u.set_meta("towerg", false)
				u.set_meta("state", "idle")
	else:
		var kind := str(t["type"])
		for u in survivors:
			if is_instance_valid(u) and u.get_meta("st", {}) == t:
				u.set_meta("st", {})
				u.set_meta("state", "idle")
		structures.erase(t)
		var refund := 6
		if kind == "farm":
			refund = 25
			wood += 12
		elif kind == "depot":
			refund = 18
			wood += 8
		elif kind == "lab":
			refund = 20
			wood += 8
		elif kind == "gate":
			refund = 10
			wood += 12
		scrap += refund
		_toast("拆除 · +%d 废料" % refund)
	_close_struct()
	_save_game()
	_update_ui()


func _struct_convert() -> void:
	if focus_struct.is_empty():
		return
	var st2: Dictionary = focus_struct
	var kind := str(st2["type"])
	var role := "depot" if kind == "farm" else "farm"
	st2["type"] = role
	var cm := {"farm": "农田", "depot": "仓库"}
	_toast("已改成%s，明早开始产出" % cm[role])
	_refresh_struct_panel()
	_save_game()


func _open_bld(b: Dictionary) -> void:''')

open(p, 'w', encoding='utf-8').write(s)
print('struct logic ok')
