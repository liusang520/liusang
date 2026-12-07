p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()
T = '\t'

def R(old, new):
    global s
    assert old in s, old[:90]
    s = s.replace(old, new, 1)

# ---------- 变量 ----------
R('var veh_panel: PanelContainer', '''var veh_panel: PanelContainer
var squad_markers: Array = []
var squad_list_panel: PanelContainer
var squad_list_vbox: VBoxContainer''')

# ---------- _ready 调用 ----------
R('''	_gen_city()
	_build_ui()''','''	_gen_city()
	_build_ui()
	_init_markers()''')

# ---------- 标识函数 ----------
R('func _toggle_minimap() -> void:','''func _make_marker(text: String, col: Color) -> Node3D:
	var root := Node3D.new()
	world_root.add_child(root)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.7, 1.7)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col.r, col.g, col.b, 0.78)
	mi.material_override = m
	root.add_child(mi)
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 60
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.outline_size = 10
	lb.outline_modulate = Color(0.05, 0.08, 0.06)
	lb.modulate = Color(1, 1, 1)
	root.add_child(lb)
	return root


func _init_markers() -> void:
	for i in range(5):
		var mk := _make_marker(SQUAD_LETTERS[i], Color(0.2, 0.72, 0.36))
		mk.visible = false
		squad_markers.append(mk)


func _squad_centroid(i: int) -> Vector3:
	var sp := Vector3.ZERO
	var n := 0
	for u in squads[i]:
		if is_instance_valid(u):
			sp += u.position
			n += 1
	if n == 0:
		return camp_pos
	return sp / float(n)


func _squad_state_text(i: int) -> String:
	if squads[i].is_empty():
		return "空"
	var u: Node3D = squads[i][0]
	var stx: String = str(u.get_meta("state", "idle"))
	match stx:
		"riding":
			return "乘车"
		"inside":
			return "驻守"
		"move", "goto":
			return "移动"
		_:
			return "待命"


func _update_markers() -> void:
	for i in range(5):
		var mk: Node3D = squad_markers[i]
		if squads[i].is_empty() or phase == "pick":
			mk.visible = false
		else:
			mk.visible = true
			mk.position = _squad_centroid(i) + Vector3(0, 3.4, 0)
	for v in vehicles:
		var mk2: Node3D = v.get("marker", null)
		if mk2 == null:
			mk2 = _make_marker("车", Color(0.85, 0.28, 0.22))
			v["marker"] = mk2
		mk2.position = v["node"].position + Vector3(0, 3.2, 0)


func _toggle_squad_list() -> void:
	squad_list_panel.visible = not squad_list_panel.visible
	if squad_list_panel.visible:
		_refresh_squad_list()


func _refresh_squad_list() -> void:
	if not squad_list_panel.visible:
		return
	for c in squad_list_vbox.get_children():
		c.queue_free()
	for i in range(5):
		var rb := Button.new()
		rb.custom_minimum_size = Vector2(380, 78)
		rb.add_theme_stylebox_override("normal", _panel_style(0.9))
		rb.add_theme_stylebox_override("hover", _panel_style(1.0))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rb.add_child(hb)
		var lt := Label.new()
		lt.text = SQUAD_LETTERS[i]
		lt.add_theme_font_size_override("font_size", 26)
		lt.custom_minimum_size = Vector2(34, 0)
		hb.add_child(lt)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(vb)
		var info := Label.new()
		if squads[i].is_empty():
			info.text = "空队 · 点「新队」编入"
			info.add_theme_font_size_override("font_size", 14)
		else:
			info.text = "%s · %d 人" % [_squad_state_text(i), squads[i].size()]
			info.add_theme_font_size_override("font_size", 14)
		vb.add_child(info)
		var hprow := HBoxContainer.new()
		hprow.add_theme_constant_override("separation", 4)
		vb.add_child(hprow)
		for u in squads[i]:
			var pb := ProgressBar.new()
			pb.custom_minimum_size = Vector2(52, 14)
			pb.min_value = 0
			pb.max_value = 100
			pb.value = int(100.0 * float(u.get_meta("hp", UNIT_HP)) / UNIT_HP)
			pb.show_percentage = false
			hprow.add_child(pb)
		var idx2 := i
		rb.pressed.connect(func():
			_select_squad(idx2)
			squad_list_panel.visible = false)
		squad_list_vbox.add_child(rb)


func _toggle_minimap() -> void:''')

# ---------- 小队面板 UI ----------
R('''	trader_panel.visible = false''','''	trader_panel.visible = false

	# 小队列表面板
	squad_list_panel = PanelContainer.new()
	squad_list_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	squad_list_panel.offset_left = -420
	squad_list_panel.offset_right = -10
	squad_list_panel.offset_top = 60
	squad_list_panel.offset_bottom = 560
	squad_list_panel.add_theme_stylebox_override("panel", _panel_style(0.96))
	ui_root.add_child(squad_list_panel)
	var slv := VBoxContainer.new()
	slv.add_theme_constant_override("separation", 8)
	squad_list_panel.add_child(slv)
	var slh := HBoxContainer.new()
	slh.add_theme_constant_override("separation", 10)
	slv.add_child(slh)
	var slt := Label.new()
	slt.text = "小队"
	slt.add_theme_font_size_override("font_size", 24)
	slt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slh.add_child(slt)
	slh.add_child(_small_btn("创建新小队", func(): _new_squad(), 120, 34))
	slh.add_child(_small_btn("×", func(): squad_list_panel.visible = false, 40, 34))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(400, 420)
	slv.add_child(sc)
	squad_list_vbox = VBoxContainer.new()
	squad_list_vbox.add_theme_constant_override("separation", 6)
	sc.add_child(squad_list_vbox)
	squad_list_panel.visible = false''')

# 队伍标签改为打开面板的按钮
R('''	var ut := Label.new()
	ut.text = "队伍"
	ut.add_theme_font_size_override("font_size", 18)
	ut.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	uh.add_child(ut)''','''	var utb := _small_btn("小队名单", func(): _toggle_squad_list(), 110, 30)
	uh.add_child(utb)''')

# ---------- 点击：标识优先 ----------
R('''	if build_mode:
		_place_selected(w)
		return
	var u := _unit_at(w)''','''	if build_mode:
		_place_selected(w)
		return
	# 悬浮圆形标识
	for i in range(5):
		if squad_markers[i].visible:
			var c: Vector3 = _squad_centroid(i)
			if Vector2(c.x - w.x, c.z - w.z).length() < 2.3:
				_select_squad(i)
				return
	for v in vehicles:
		if Vector2(v["node"].position.x - w.x, v["node"].position.z - w.z).length() < 2.8:
			_open_vehicle(v)
			return
	var u := _unit_at(w)''')

# ---------- 每帧刷新 ----------
R('''func _update_ui() -> void:
	if build_palette != null and build_palette.visible:''','''func _update_ui() -> void:
	_update_markers()
	if squad_list_panel != null and squad_list_panel.visible:
		_refresh_squad_list()
	if build_palette != null and build_palette.visible:''')

open(p, 'w', encoding='utf-8').write(s)
print('v15 ok')
