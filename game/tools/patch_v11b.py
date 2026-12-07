p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()
T = '\t'

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------- 真实楼顶高度 ----------
R('func _role_color(role: String) -> Color:', '''func _node_top(n: Node) -> float:
	var top := 0.0
	for c in n.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			top = max(top, mi.position.y + mi.get_aabb().end.y)
		top = max(top, _node_top(c))
	return top


func _role_color(role: String) -> Color:''')
s = s.replace('box(mk, Vector3(1.2, 0.9, 1.2), Vector3(0, float(b["h"]) + 0.35, 0), col, 0.5)',
              'var top := _node_top(bn)\n\tbox(mk, Vector3(1.2, 0.9, 1.2), Vector3(0, top + 0.5, 0), col, 0.5)')
s = s.replace('rr.position = Vector3(0, float(b["h"]) + 2.6, 0)', 'rr.position = Vector3(0, top + 2.6, 0)')
s = s.replace('lb.position = Vector3(0, float(b["h"]) + 4.6, 0)', 'lb.position = Vector3(0, top + 4.6, 0)')
s = s.replace('\t\tlbl.position = Vector3(0, float(b["h"]) + 3.0, 0)\n\t\tlbl.no_depth_test = true',
              '\t\tlbl.position = Vector3(0, _node_top(b["node"]) + 3.0, 0)\n\t\tlbl.no_depth_test = true')

# ---------- 文案：营地 → 总部 ----------
R('lbl_hp.text = "营地完整度 %d / %d" % [int(camp_hp), int(camp_max)]',
  'lbl_hp.text = "总部完好度 %d / %d" % [int(camp_hp), int(camp_max)]')
R('lbl_squad.text = "点楼=进楼搜刮"', 'lbl_squad.text = "点楼=进楼搜刮 · 点自己人=选队"')

# ---------- 建筑面板：拆迁 + 四种改造 ----------
R('''	var ah := HBoxContainer.new()
	ah.add_theme_constant_override("separation", 6)
	bv.add_child(ah)
	ah.add_child(_small_btn("拆除", func(): _demolish_bld(), 90, 34))
	ah.add_child(_small_btn("改农田", func(): _convert_bld("farm"), 100, 34))
	ah.add_child(_small_btn("改仓库", func(): _convert_bld("depot"), 100, 34))''',
'''	var ah := HBoxContainer.new()
	ah.add_theme_constant_override("separation", 5)
	bv.add_child(ah)
	ah.add_child(_small_btn("拆除", func(): _demolish_bld(), 86, 34))
	ah.add_child(_small_btn("改仓库", func(): _convert_bld("depot"), 86, 34))
	ah.add_child(_small_btn("改避难所", func(): _convert_bld("shelter"), 96, 34))
	var ah2 := HBoxContainer.new()
	ah2.add_theme_constant_override("separation", 5)
	bv.add_child(ah2)
	ah2.add_child(_small_btn("改厨房", func(): _convert_bld("kitchen"), 86, 34))
	ah2.add_child(_small_btn("改研究站", func(): _convert_bld("lab"), 96, 34))
	ah2.add_child(_small_btn("改医务室", func(): _convert_bld("clinic"), 96, 34))''')
R('bld_panel.offset_bottom = 400', 'bld_panel.offset_bottom = 452')

# ---------- 拆迁：任务化 ----------
old_start = s.index('func _demolish_bld() -> void:')
old_end = s.index('func _structure_at(w: Vector3, max_d: float) -> Variant:')
s = s[:old_start] + '''func _demolish_bld() -> void:
	if focus_bld.is_empty():
		return
	var b: Dictionary = focus_bld
	if str(b.get("role", "")) == "hq":
		_toast("总部不能拆")
		return
	if float(b.get("demo", 0.0)) > 0.0:
		b["demo"] = 0.0
		_toast("已取消拆迁")
		_refresh_bld_panel()
		return
	var rad: float = float(b["rad"])
	b["demo"] = 0.001
	b["demo_total"] = 16.0 + rad * 4.0
	b["demo_req"] = clampi(int(rad / 1.6) + 1, 1, 4)
	_toast("开始拆迁 · 需要 %d 名工人，派工人进驻后进度才会走" % int(b["demo_req"]))
	_play_sfx("res://audio/build.wav", -12.0)
	_refresh_bld_panel()


func _demo_tick(dt: float) -> void:
	for b in buildings:
		if float(b.get("demo", 0.0)) <= 0.0:
			continue
		var w: int = int(b["workers"])
		if w <= 0:
			continue
		var total: float = max(1.0, float(b.get("demo_total", 20.0)))
		b["demo"] = min(1.0, float(b["demo"]) + dt * (float(w) / float(int(b.get("demo_req", 1)))) / total)
		if float(b["demo"]) >= 1.0:
			_finish_demo(b)


func _finish_demo(b: Dictionary) -> void:
	var rad: float = float(b["rad"])
	var gain_s := 14 + int(rad * 6.0) + int(float(b["stock"]) * 0.1)
	var gain_w := 8 + int(rad * 3.0)
	scrap += gain_s
	wood += gain_w
	var bn: Node3D = b["node"]
	if is_instance_valid(bn):
		_damage_effect(bn.position)
		bn.queue_free()
	for u in survivors:
		if u.get_meta("bld", null) != null and u.get_meta("bld") == b:
			u.set_meta("bld", null)
			u.set_meta("inside", false)
	if b == hq_bld:
		hq_bld = {}
	buildings.erase(b)
	_close_bld()
	_toast("拆除完成 · +%d 废料 +%d 木料" % [gain_s, gain_w])
	_play_sfx("res://audio/build.wav", -6.0)
	_save_game()
	_update_ui()


func _convert_bld(role: String) -> void:
	if focus_bld.is_empty():
		return
	var b: Dictionary = focus_bld
	if str(b.get("role", "")) == "hq":
		_toast("总部不能再改造")
		return
	if float(b.get("demo", 0.0)) > 0.0:
		_toast("拆迁中，先取消拆迁")
		return
	if str(b.get("role", "")) == role:
		_toast("这栋已经是%s了" % _role_name(role))
		return
	var rad: float = float(b["rad"])
	var cs := {"depot": 20, "shelter": 15, "kitchen": 25, "lab": 30, "clinic": 35}
	var cw := {"depot": 10, "shelter": 20, "kitchen": 15, "lab": 10, "clinic": 20}
	var cost_s: int = int(cs.get(role, 20)) + int(rad * 2.0)
	var cost_w: int = int(cw.get(role, 10)) + int(rad)
	if scrap < cost_s or wood < cost_w:
		_toast("改造 %s 要 %d 废料 %d 木料" % [_role_name(role), cost_s, cost_w])
		return
	scrap -= cost_s
	wood -= cost_w
	var old_role := str(b.get("role", ""))
	b["role"] = role
	b["node"].set_meta("role", role)
	_mark_role(b)
	if role == "depot":
		b["stock_max"] = float(b["stock_max"]) + 40.0
	if old_role == "depot":
		b["stock_max"] = max(60.0, float(b["stock_max"]) - 40.0)
	if old_role == "shelter":
		survivor_cap = max(8, survivor_cap - 2)
	if role == "shelter":
		survivor_cap += 2
	_toast("已改造为%s · 派工人进驻后每天产出" % _role_name(role))
	_play_sfx("res://audio/build.wav", -6.0)
	_refresh_bld_panel()
	_save_game()
	_update_ui()


''' + s[old_end:]

# ---------- 面板刷新：拆迁进度 ----------
R('''	var role := str(focus_bld.get("role", ""))
	if role != "":
		bld_stock.text += "  · 已改造为" + ("农田" if role == "farm" else "仓库")''',
'''	var role := str(focus_bld.get("role", ""))
	if role != "":
		bld_stock.text += "  · 性质：" + _role_name(role)
	var demo: float = float(focus_bld.get("demo", 0.0))
	if demo > 0.0:
		bld_bar.value = clamp(demo * 100.0, 0.0, 100.0)
		bld_sub.text = "拆迁中 %d%% · 需 %d 名工人，现在 %d 名" % [int(demo * 100.0), int(focus_bld.get("demo_req", 1)), int(focus_bld["workers"])]
	else:
		bld_sub.text = "占地 %d m · 楼层高度 %d m" % [int(float(focus_bld["rad"]) * 2.0), int(float(focus_bld["h"]))]''')

# ---------- _process：拆迁推进 + 拆迁中停止产出 ----------
R('''	for b in buildings:
		if b["workers"] <= 0 or b["stock"] <= 0.0:
			continue''',
'''	_demo_tick(dt)
	for b in buildings:
		if float(b.get("demo", 0.0)) > 0.0:
			continue
		if b["workers"] <= 0 or b["stock"] <= 0.0:
			continue''')

# ---------- 每日结算：改造设施产出 ----------
R('''	var supply := 4
	var farm_gain := 0
	for b in buildings:
		var role := str(b.get("role", ""))
		if role == "farm":''',
'''	var shelters := 0
	for b in buildings:
		var brole := str(b.get("role", ""))
		var bw: int = int(b["workers"])
		if brole == "kitchen":
			_deposit("food", 2 + 2 * bw)
		elif brole == "lab":
			tech += 1 + bw
		elif brole == "depot":
			_deposit("scrap", 2)
			_deposit("wood", 2)
		elif brole == "shelter":
			shelters += 1
		elif brole == "clinic":
			for u in survivors:
				u.set_meta("hp", min(100.0, float(u.get_meta("hp", 100.0)) + 8.0 + 4.0 * float(bw)))
	survivor_cap = 8 + shelters * 2
	if shelters > 0:
		_toast("避难所 %d 栋 · 人口上限 %d" % [shelters, survivor_cap])
	for b in buildings:
		if str(b.get("role", "")) == "farm":''')

open(p, 'w', encoding='utf-8').write(s)
print('v11b ok')
