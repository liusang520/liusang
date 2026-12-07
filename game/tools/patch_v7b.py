p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------------- 5. 队伍指令 ----------------
R('func _nearest_field_unit(pos: Vector3, max_d: float) -> Node3D:',
'''func _nearest_field_unit(pos: Vector3, max_d: float) -> Node3D:
	var best: Node3D = null
	var bd := max_d
	for u in survivors:
		if not is_instance_valid(u):
			continue
		if bool(u.get_meta("inside", false)):
			continue
		var d := Vector2(u.position.x - pos.x, u.position.z - pos.z).length()
		if d < bd:
			bd = d
			best = u
	return best


func _squad_cross(b: Dictionary, u: Node3D) -> float:
	var squads_in := 0
	for i in range(squads.size()):
		for m in squads[i]:
			if is_instance_valid(m) and bool(m.get_meta("inside", false)) and m.get_meta("bld", {}) == b:
				squads_in += 1
				break
	if squads_in >= 2:
		return 2.0
	if squads_in == 1:
		return 1.5
	return 1.0


func _squad_count(i: int) -> int:
	var n := 0
	for m in squads[i]:
		if is_instance_valid(m):
			n += 1
	return n


func _unit_squad(u: Node3D) -> int:
	return int(u.get_meta("squad", 0))


func _select_squad(i: int) -> void:
	sel_squad = i
	if squads[i].is_empty():
		_toast("%s队还没有人，点「新队」从待命者里编队" % SQUAD_LETTERS[i])
		_clear_selection()
		return
	_select_units(squads[i].duplicate())
	_toast("%s队 · %d 人 · %s · %s" % [SQUAD_LETTERS[i], squads[i].size(), squad_weapon[i], squad_order[i]])


func _squad_enter(b: Dictionary) -> void:
	if selected_units.is_empty():
		_toast("先选中一队（点左下角队名）")
		return
	if b["stock"] <= 0.0:
		_toast("这栋楼已经被搬空了")
		return
	var k := 0
	for u in selected_units:
		if not is_instance_valid(u):
			continue
		u.set_meta("bld", b)
		u.set_meta("state", "goto")
		var rad: float = float(b["rad"]) + 1.6
		var a: float = TAU * float(k) / max(1.0, float(selected_units.size()))
		u.set_meta("dest", Vector3(b["pos"].x + cos(a) * rad, 0, b["pos"].z + sin(a) * rad))
		k += 1
	var si := _unit_squad(selected_units[0])
	squad_order[si] = "搜刮中"
	b["squad_in"] = int(b.get("squad_in", 0)) + 1
	_open_bld(b)
	_toast("%s队进楼搜刮（人到齐后开始搬）" % SQUAD_LETTERS[si])


func _squad_guard() -> void:
	if selected_units.is_empty():
		_toast("先选中一队")
		return
	for u in selected_units:
		if not is_instance_valid(u):
			continue
		u.set_meta("state", "guard")
		u.set_meta("dest", u.position)
	var b: Dictionary = selected_units[0].get_meta("bld", {})
	var si := _unit_squad(selected_units[0])
	squad_order[si] = "驻守楼内" if not b.is_empty() else "警戒"
	_toast("%s队就地驻守，交叉火力加成生效" % SQUAD_LETTERS[si])


func _squad_home() -> void:
	if selected_units.is_empty():
		_toast("先选中一队")
		return
	for u in selected_units:
		if not is_instance_valid(u):
			continue
		var b2: Dictionary = u.get_meta("bld", {})
		if not b2.is_empty() and bool(u.get_meta("inside", false)):
			b2["workers"] = max(0, int(b2["workers"]) - 1)
		_set_inside(u, false)
		u.set_meta("bld", {})
		u.set_meta("state", "return")
		u.set_meta("dest", u.get_meta("home", Vector3.ZERO))
	var si := _unit_squad(selected_units[0])
	squad_order[si] = "回营"
	_toast("%s队撤回营地" % SQUAD_LETTERS[si])


func _new_squad() -> void:
	var free: Array = []
	for u in survivors:
		if not is_instance_valid(u):
			continue
		if not u.get_meta("bld", {}).is_empty():
			continue
		if squads[_unit_squad(u)].size() <= 1:
			continue
		free.append(u)
	if free.is_empty():
		_toast("没有可编队的闲置人手")
		return
	var idx := -1
	for i in range(squads.size()):
		if squads[i].is_empty():
			idx = i
			break
	if idx < 0:
		_toast("五队已满，只能从现有队里调人")
		return
	for u in free:
		if squads[idx].size() >= SQUAD_MAX:
			break
		u.set_meta("squad", idx)
		u.set_meta("state", "idle")
		squads[_unit_squad(u)].erase(u)
		squads[idx].append(u)
	squad_order[idx] = "待命"
	_toast("编成 %s队 · %d 人" % [SQUAD_LETTERS[idx], squads[idx].size()])


func _set_inside(u: Node3D, on: bool) -> void:
	u.set_meta("inside", on)
	u.visible = not on
	if on:
		u.position.y = 0.0''')

open(p, 'w', encoding='utf-8').write(s)
print('v7 part2 ok')
