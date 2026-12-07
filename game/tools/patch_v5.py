p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()

def cut(a, b, new):
    global s
    i = s.index(a)
    j = s.index(b, i + len(a))
    s = s[:i] + new + s[j:]

ui = '''func _panel_style(alpha := 0.9) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.09, alpha)
	sb.border_color = Color(0.32, 0.62, 0.45, 0.75)
	sb.set_border_width_all(1)
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _small_btn(text: String, cb: Callable, w := 56, h := 38) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.13, 0.15, 0.9)
	sb.border_color = Color(0.35, 0.55, 0.45, 0.8)
	sb.set_border_width_all(1)
	sb.corner_radius_top_left = 3
	sb.corner_radius_top_right = 3
	sb.corner_radius_bottom_left = 3
	sb.corner_radius_bottom_right = 3
	b.add_theme_stylebox_override("normal", sb)
	var sb2: StyleBoxFlat = sb.duplicate()
	sb2.bg_color = Color(0.18, 0.34, 0.24, 0.95)
	b.add_theme_stylebox_override("hover", sb2)
	b.add_theme_stylebox_override("pressed", sb2)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(cb)
	return b


func _build_ui() -> void:
	hud = CanvasLayer.new()
	add_child(hud)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)

	var theme := Theme.new()
	var font: Font = null
	if FileAccess.file_exists("res://fonts/cjk.otf"):
		font = load("res://fonts/cjk.otf")
	if font != null:
		theme.default_font = font
	theme.default_font_size = 18
	root.theme = theme

	# ---------------- 顶部栏 ----------------
	var top := PanelContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 0
	top.offset_right = 0
	top.offset_top = 0
	top.offset_bottom = 50
	var tsb := _panel_style(0.92)
	tsb.content_margin_left = 14
	tsb.content_margin_right = 14
	tsb.content_margin_top = 4
	tsb.content_margin_bottom = 4
	top.add_theme_stylebox_override("panel", tsb)
	root.add_child(top)

	var thb := HBoxContainer.new()
	thb.add_theme_constant_override("separation", 18)
	top.add_child(thb)

	lbl_res = Label.new()
	lbl_res.add_theme_font_size_override("font_size", 17)
	thb.add_child(lbl_res)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thb.add_child(spacer)

	lbl_clock = Label.new()
	lbl_clock.add_theme_font_size_override("font_size", 17)
	lbl_clock.add_theme_color_override("font_color", Color(0.85, 0.9, 0.85))
	thb.add_child(lbl_clock)

	# 速度控制
	var sp := HBoxContainer.new()
	sp.add_theme_constant_override("separation", 4)
	thb.add_child(sp)
	var labels := ["⏸", "1×", "2×", "3×"]
	for i in range(4):
		var b := _small_btn(labels[i], func(): _set_speed(float(i)), 46, 34)
		sp.add_child(b)
		btn_speed.append(b)

	# ---------------- 左侧任务栏 ----------------
	var tasks_p := PanelContainer.new()
	tasks_p.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	tasks_p.offset_left = 8
	tasks_p.offset_top = 58
	tasks_p.offset_right = 300
	tasks_p.offset_bottom = 246
	tasks_p.add_theme_stylebox_override("panel", _panel_style(0.85))
	root.add_child(tasks_p)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 4)
	tasks_p.add_child(tv)
	var ttitle := Label.new()
	ttitle.text = "任务"
	ttitle.add_theme_font_size_override("font_size", 20)
	ttitle.add_theme_color_override("font_color", Color(0.9, 0.95, 0.7))
	tv.add_child(ttitle)
	tasks = [
		{"t": "撑过第 3 天", "done": false},
		{"t": "建成 2 座自动塔", "done": false},
		{"t": "招募到 6 名幸存者", "done": false},
		{"t": "搬空 4 栋建筑", "done": false},
		{"t": "活到第 7 天", "done": false},
	]
	for i in range(tasks.size()):
		var l := Label.new()
		l.text = "□ " + str(tasks[i]["t"])
		l.add_theme_font_size_override("font_size", 16)
		tv.add_child(l)
		task_labels.append(l)

	# ---------------- 右侧建筑面板 ----------------
	bld_panel = PanelContainer.new()
	bld_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	bld_panel.offset_left = -330
	bld_panel.offset_right = -8
	bld_panel.offset_top = 58
	bld_panel.offset_bottom = 400
	bld_panel.add_theme_stylebox_override("panel", _panel_style(0.95))
	bld_panel.visible = false
	root.add_child(bld_panel)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 8)
	bld_panel.add_child(bv)

	var bhead := HBoxContainer.new()
	bv.add_child(bhead)
	bld_title = Label.new()
	bld_title.text = "商业楼"
	bld_title.add_theme_font_size_override("font_size", 22)
	bld_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bhead.add_child(bld_title)
	var close_b := _small_btn("✕", func(): _close_bld(), 40, 34)
	bhead.add_child(close_b)

	bld_sub = Label.new()
	bld_sub.add_theme_font_size_override("font_size", 15)
	bld_sub.add_theme_color_override("font_color", Color(0.7, 0.78, 0.72))
	bv.add_child(bld_sub)

	bld_stock = Label.new()
	bld_stock.add_theme_font_size_override("font_size", 16)
	bv.add_child(bld_stock)

	bld_bar = ProgressBar.new()
	bld_bar.min_value = 0
	bld_bar.max_value = 100
	bld_bar.value = 100
	bld_bar.custom_minimum_size = Vector2(0, 20)
	bld_bar.show_percentage = false
	bv.add_child(bld_bar)

	var wh := HBoxContainer.new()
	wh.add_theme_constant_override("separation", 8)
	bv.add_child(wh)
	var wl := Label.new()
	wl.text = "工人"
	wl.add_theme_font_size_override("font_size", 16)
	wh.add_child(wl)
	bld_workers = Label.new()
	bld_workers.text = "0"
	bld_workers.add_theme_font_size_override("font_size", 18)
	bld_workers.custom_minimum_size = Vector2(34, 0)
	wh.add_child(bld_workers)
	wh.add_child(_small_btn("+", func(): _panel_add_worker(), 46, 34))
	wh.add_child(_small_btn("−", func(): _panel_remove_worker(), 46, 34))
	wh.add_child(_small_btn("召回", func(): _panel_recall(), 68, 34))

	var pl := Label.new()
	pl.text = "优先级"
	pl.add_theme_font_size_override("font_size", 16)
	bv.add_child(pl)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 6)
	bv.add_child(ph)
	var pnames := ["低", "中", "高"]
	for i in range(3):
		var b2 := _small_btn(pnames[i], func(): _panel_set_prio(i), 60, 34)
		ph.add_child(b2)
		bld_prio.append(b2)

	var hint := Label.new()
	hint.text = "派工人进驻后开始产出，优先级越高搬得越快"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.6, 0.68, 0.62))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(hint)

	# ---------------- 左下队伍面板 ----------------
	var up := PanelContainer.new()
	up.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	up.offset_left = 8
	up.offset_top = -300
	up.offset_right = 268
	up.offset_bottom = -96
	up.add_theme_stylebox_override("panel", _panel_style(0.85))
	root.add_child(up)

	unit_panel = VBoxContainer.new()
	unit_panel.add_theme_constant_override("separation", 2)
	up.add_child(unit_panel)

	var uh := HBoxContainer.new()
	uh.add_theme_constant_override("separation", 4)
	unit_panel.add_child(uh)
	var ut := Label.new()
	ut.text = "队伍"
	ut.add_theme_font_size_override("font_size", 18)
	ut.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	uh.add_child(ut)
	for i in range(3):
		var chip := _small_btn("%s队" % char(65 + i), func(): _select_units(squads[i].duplicate()), 54, 32)
		uh.add_child(chip)

	for i in range(MAX_SURVIVORS):
		var row := Label.new()
		row.text = ""
		row.add_theme_font_size_override("font_size", 15)
		unit_panel.add_child(row)
		unit_rows.append(row)

	# ---------------- 底部按钮条 ----------------
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 280
	bar.offset_right = -12
	bar.offset_top = -84
	bar.offset_bottom = -14
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_theme_constant_override("separation", 10)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar)

	bar.add_child(_make_btn("全员", func(): _select_units(survivors.duplicate())))
	bar.add_child(_make_btn("建塔  %d 废料" % TOWER_COST, func(): _toggle_build()))
	bar.add_child(_make_btn("招募  %d 食物" % RECRUIT_COST, func(): _recruit()))
	bar.add_child(_make_btn("修墙  %d 废料" % REPAIR_COST, func(): _repair()))

	# 提示
	lbl_tip = Label.new()
	lbl_tip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	lbl_tip.offset_left = 280
	lbl_tip.offset_right = -16
	lbl_tip.offset_top = -122
	lbl_tip.offset_bottom = -86
	lbl_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_tip.add_theme_color_override("font_color", Color(0.95, 0.9, 0.55))
	root.add_child(lbl_tip)

	# ---------------- 结束面板 ----------------
	over_panel = Control.new()
	over_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over_panel.visible = false
	root.add_child(over_panel)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over_panel.add_child(dim)
	var over_lbl := Label.new()
	over_lbl.name = "OverText"
	over_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	over_lbl.add_theme_font_size_override("font_size", 40)
	over_panel.add_child(over_lbl)
	var again := _make_btn("重新开始", func(): _restart())
	again.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	again.offset_left = -90
	again.offset_right = 90
	again.offset_top = 60
	again.offset_bottom = 120
	over_panel.add_child(again)

	_update_ui()


var unit_rows: Array = []


func _set_speed(v: float) -> void:
	time_scale = v
	for i in range(btn_speed.size()):
		var b: Button = btn_speed[i]
		var on := (v == float(i))
		b.modulate = Color(1, 1, 1) if on else Color(0.55, 0.6, 0.58)
	if v == 0.0:
		_toast("已暂停")
	else:
		_toast("速度 ×%d" % int(v))


func _open_bld(b: Dictionary) -> void:
	focus_bld = b
	bld_panel.visible = true
	_refresh_bld_panel()


func _close_bld() -> void:
	focus_bld = {}
	bld_panel.visible = false


func _panel_add_worker() -> void:
	if focus_bld.is_empty():
		return
	if _assign_worker(focus_bld):
		_refresh_bld_panel()


func _panel_remove_worker() -> void:
	if focus_bld.is_empty():
		return
	_release_worker(focus_bld)
	_refresh_bld_panel()


func _panel_recall() -> void:
	if focus_bld.is_empty():
		return
	while int(focus_bld["workers"]) > 0:
		_release_worker(focus_bld)
	_refresh_bld_panel()


func _panel_set_prio(v: int) -> void:
	if focus_bld.is_empty():
		return
	focus_bld["prio"] = v
	_refresh_bld_panel()


func _kind_name(k: String) -> String:
	if k == "food":
		return "食物"
	if k == "ammo":
		return "弹药"
	if k == "med":
		return "药品"
	return "废料"


func _refresh_bld_panel() -> void:
	if focus_bld.is_empty():
		bld_panel.visible = false
		return
	bld_panel.visible = true
	var sm: float = float(focus_bld["stock_max"])
	bld_title.text = "建筑 · " + _kind_name(str(focus_bld["kind"]))
	bld_sub.text = "占地 %d m · 楼层高度 %d m" % [int(float(focus_bld["rad"]) * 2.0), int(float(focus_bld["h"]))]
	bld_stock.text = "剩余%s：%d / %d" % [_kind_name(str(focus_bld["kind"])), int(float(focus_bld["stock"])), int(sm)]
	bld_bar.value = clamp(100.0 * float(focus_bld["stock"]) / max(1.0, sm), 0.0, 100.0)
	bld_workers.text = str(focus_bld["workers"])
	var _i := 0
	for i in range(3):
		var b: Button = bld_prio[i]
		b.modulate = Color(1, 1, 1) if int(focus_bld["prio"]) == i else Color(0.6, 0.64, 0.62)


func _update_tasks() -> void:
	if task_labels.is_empty():
		return
	var emptied := 0
	for b in buildings:
		if float(b["stock"]) <= 0.0:
			emptied += 1
	tasks[0]["done"] = day >= 3
	tasks[1]["done"] = towers.size() >= 2
	tasks[2]["done"] = survivors.size() >= 6
	tasks[3]["done"] = emptied >= 4
	tasks[4]["done"] = day >= 7
	for i in range(task_labels.size()):
		var l: Label = task_labels[i]
		var done: bool = tasks[i]["done"]
		l.text = ("✓ " if done else "□ ") + str(tasks[i]["t"])
		l.add_theme_color_override("font_color", Color(0.55, 0.9, 0.6) if done else Color(0.86, 0.88, 0.84))


'''
cut('func _build_ui() -> void:', 'func _make_btn(', ui)

# ---------- _update_ui 重写 ----------
upd = '''func _update_ui() -> void:
	lbl_res.text = "人力 %d  废料 %d  食物 %d  弹药 %d  药品 %d" % [survivors.size(), scrap, food, ammo, med]
	var state := "白天" if phase == "day" else "夜晚"
	lbl_clock.text = "第 %d 天 · %s · %02d 秒" % [day, state, int(max(0.0, phase_t))]
	lbl_hp.text = "营地完整度 %d / %d" % [int(camp_hp), int(camp_max)]
	# 队伍列表
	if not unit_rows.is_empty():
		for i in range(unit_rows.size()):
			var row: Label = unit_rows[i]
			if i < survivors.size() and is_instance_valid(survivors[i]):
				var u: Node3D = survivors[i]
				var stn: String = str(u.get_meta("state", "idle"))
				var stx := "待命"
				if stn == "goto" or stn == "move":
					stx = "移动"
				elif stn == "work":
					stx = "作业"
				elif stn == "return":
					stx = "返程"
				var hp2: float = float(u.get_meta("hp", UNIT_HP))
				var mark := "▶" if selected_units.has(u) else "·"
				row.text = "%s %d 号 · %s · %d%%" % [mark, i + 1, stx, int(100.0 * hp2 / UNIT_HP)]
				row.add_theme_color_override("font_color", Color(0.9, 0.95, 0.6) if selected_units.has(u) else Color(0.82, 0.86, 0.82))
			else:
				row.text = ""
	# 选中信息
	if selected_units.is_empty():
		lbl_phase.text = "未选人 · 点队伍或点幸存者"
	else:
		var hp_sum := 0.0
		for u in selected_units:
			if is_instance_valid(u):
				hp_sum += float(u.get_meta("hp", UNIT_HP))
		lbl_phase.text = "已选 %d 人 · 状态 %d%%" % [selected_units.size(), int(100.0 * hp_sum / max(1.0, UNIT_HP * selected_units.size()))]


'''
cut('func _update_ui() -> void:', 'func _toast(', upd)

# lbl_phase / lbl_hp 位置（右上角小字，位于 clock 下方）
s = s.replace('''	lbl_phase.offset_top = 62
	lbl_phase.offset_bottom = 110''', '''	lbl_phase.offset_top = 56
	lbl_phase.offset_bottom = 104''')

# 存档加药品
s = s.replace('''		"ammo": ammo,''', '''		"ammo": ammo,
		"med": med,''')
s = s.replace('''	ammo = int(data.get("ammo", 30))''', '''	ammo = int(data.get("ammo", 30))
	med = int(data.get("med", 6))''')

open(p, 'w', encoding='utf-8').write(s)
print('v5 ui patched')
