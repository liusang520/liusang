p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()
T = '\t'

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------- 变量 ----------
R('var ui_root: Control', '''var ui_root: Control
var menu_panel: Control
var pause_panel: Control
var settings_panel: Control
var btn_continue: Button
var has_save := false
var bgm_vol_db := 0.0
var sfx_vol_db := 0.0
var prev_speed := 1.0''')

# ---------- 顶部栏命名，供隐藏 ----------
R(T+'top.add_theme_stylebox_override("panel", tsb)\n'+T+'root.add_child(top)',
  T+'top.name = "TopBar"\n'+T+'top.add_theme_stylebox_override("panel", tsb)\n'+T+'root.add_child(top)')

# ---------- _ready 改成“主菜单优先” ----------
R('''	var loaded := _load_game()
	if loaded:
		_build_camp()
		_set_phase("day")
		cam_target = camp_pos
		cam_dist = 26.0
		_update_camera()
	else:
		_begin_pick()
	if OS.has_environment("SHOT"):
		_shot_mode()
	if loaded:
		_toast("读档 · 第 %d 天 · 总部已就位" % day)
	else:
		_toast("选一处发光的建筑作为总部，点它开工")''','''	var want_new := false
	if FileAccess.file_exists("user://newgame.flag"):
		var df := DirAccess.open("user://")
		if df != null:
			df.remove("newgame.flag")
		want_new = true
	var loaded := false
	if not want_new:
		loaded = _load_game()
	has_save = loaded
	_build_menu()
	if OS.has_environment("SHOT"):
		if loaded:
			_build_camp()
			_set_phase("day")
			cam_target = camp_pos
			cam_dist = 26.0
			_update_camera()
		else:
			_begin_pick()
		_shot_mode()
		return
	if want_new:
		_begin_game(false)
	else:
		_show_menu()''')

# ---------- 菜单/设置/暂停 UI ----------
R('func _build_ui() -> void:', '''func _build_menu() -> void:
	# 主菜单
	menu_panel = Control.new()
	menu_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(menu_panel)
	var mbg := ColorRect.new()
	mbg.color = Color(0.04, 0.06, 0.07, 0.96)
	mbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_panel.add_child(mbg)
	var mv := VBoxContainer.new()
	mv.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	mv.offset_left = -190
	mv.offset_right = 190
	mv.offset_top = -250
	mv.offset_bottom = 250
	mv.add_theme_constant_override("separation", 14)
	mv.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_panel.add_child(mv)
	var mt := Label.new()
	mt.text = "末日街区"
	mt.add_theme_font_size_override("font_size", 54)
	mt.add_theme_color_override("font_color", Color(0.92, 0.95, 0.72))
	mt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(mt)
	var msub := Label.new()
	msub.text = "DEAD BLOCK · 守住你的街区"
	msub.add_theme_font_size_override("font_size", 18)
	msub.add_theme_color_override("font_color", Color(0.6, 0.7, 0.62))
	msub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(msub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	mv.add_child(gap)
	btn_continue = _big_btn("继续游戏", func(): _menu_continue())
	mv.add_child(btn_continue)
	mv.add_child(_big_btn("新游戏", func(): _menu_new()))
	mv.add_child(_big_btn("设置", func(): _open_settings()))
	mv.add_child(_big_btn("制作名单", func(): _menu_credits()))
	mv.add_child(_big_btn("退出", func(): get_tree().quit()))
	var foot := Label.new()
	foot.text = "© 2026 Dead Block · 素材 Kenney (CC0) / 字体 Noto Sans SC"
	foot.add_theme_font_size_override("font_size", 13)
	foot.add_theme_color_override("font_color", Color(0.45, 0.52, 0.48))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -40
	menu_panel.add_child(foot)
	menu_panel.visible = false

	# 暂停菜单
	pause_panel = Control.new()
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(pause_panel)
	var pbg := ColorRect.new()
	pbg.color = Color(0.03, 0.05, 0.06, 0.82)
	pbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.add_child(pbg)
	var pv := VBoxContainer.new()
	pv.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pv.offset_left = -170
	pv.offset_right = 170
	pv.offset_top = -190
	pv.offset_bottom = 190
	pv.add_theme_constant_override("separation", 12)
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pause_panel.add_child(pv)
	var pt := Label.new()
	pt.text = "已暂停"
	pt.add_theme_font_size_override("font_size", 34)
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(pt)
	pv.add_child(_big_btn("继续", func(): _close_pause()))
	pv.add_child(_big_btn("设置", func(): _open_settings()))
	pv.add_child(_big_btn("返回主菜单", func(): _back_to_menu()))
	pause_panel.visible = false

	# 设置
	settings_panel = Control.new()
	settings_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(settings_panel)
	var sbg := ColorRect.new()
	sbg.color = Color(0.03, 0.05, 0.06, 0.9)
	sbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_panel.add_child(sbg)
	var sv := VBoxContainer.new()
	sv.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	sv.offset_left = -230
	sv.offset_right = 230
	sv.offset_top = -180
	sv.offset_bottom = 180
	sv.add_theme_constant_override("separation", 12)
	settings_panel.add_child(sv)
	var stt := Label.new()
	stt.text = "设置"
	stt.add_theme_font_size_override("font_size", 30)
	stt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(stt)
	var ml := Label.new()
	ml.text = "背景音乐"
	ml.add_theme_font_size_override("font_size", 16)
	sv.add_child(ml)
	var msl := HSlider.new()
	msl.min_value = -30.0
	msl.max_value = 6.0
	msl.step = 1.0
	msl.value = bgm_vol_db
	msl.custom_minimum_size = Vector2(0, 34)
	msl.value_changed.connect(func(v: float):
		bgm_vol_db = v
		if bgm != null:
			bgm.volume_db = -8.0 + v
		_save_settings())
	sv.add_child(msl)
	var sl := Label.new()
	sl.text = "音效"
	sl.add_theme_font_size_override("font_size", 16)
	sv.add_child(sl)
	var ssl := HSlider.new()
	ssl.min_value = -30.0
	ssl.max_value = 6.0
	ssl.step = 1.0
	ssl.value = sfx_vol_db
	ssl.custom_minimum_size = Vector2(0, 34)
	ssl.value_changed.connect(func(v: float):
		sfx_vol_db = v
		_save_settings())
	sv.add_child(ssl)
	var hint2 := Label.new()
	hint2.text = "调整在主界面和暂停菜单里都生效"
	hint2.add_theme_font_size_override("font_size", 13)
	hint2.add_theme_color_override("font_color", Color(0.6, 0.68, 0.62))
	sv.add_child(hint2)
	sv.add_child(_big_btn("重置存档", func(): _menu_new()))
	sv.add_child(_big_btn("关闭", func(): _close_settings()))
	settings_panel.visible = false
	_load_settings()


func _big_btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(360, 58)
	b.add_theme_font_size_override("font_size", 22)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.15, 0.13, 0.9)
	sb.border_color = Color(0.32, 0.55, 0.4, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	b.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate() as StyleBoxFlat
	sbh.bg_color = Color(0.17, 0.28, 0.2, 0.95)
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sbh)
	b.pressed.connect(cb)
	return b


func _show_menu() -> void:
	phase = "menu"
	time_scale = 0.0
	menu_panel.visible = true
	pause_panel.visible = false
	settings_panel.visible = false
	btn_continue.disabled = not has_save
	_pick_hud(false)


func _menu_continue() -> void:
	if not has_save:
		_toast("没有存档，先开新局")
		return
	menu_panel.visible = false
	_begin_game(true)


func _menu_new() -> void:
	menu_panel.visible = false
	settings_panel.visible = false
	if FileAccess.file_exists(SAVE_PATH):
		var df := DirAccess.open("user://")
		if df != null:
			df.remove("deadblock_save.json")
	var nf := FileAccess.open("user://newgame.flag", FileAccess.WRITE)
	if nf != null:
		nf.store_string("1")
		nf.close()
	get_tree().reload_current_scene()


func _begin_game(cont: bool) -> void:
	time_scale = 1.0
	if cont:
		_build_camp()
		cam_target = camp_pos
		cam_dist = 26.0
		_update_camera()
		_set_phase("day")
		_pick_hud(true)
		_toast("继续 · 第 %d 天" % day)
	else:
		_begin_pick()


func _open_settings() -> void:
	settings_panel.visible = true
	menu_panel.visible = false
	pause_panel.visible = false


func _close_settings() -> void:
	settings_panel.visible = false
	if phase == "menu":
		menu_panel.visible = true
	else:
		pause_panel.visible = true


func _menu_credits() -> void:
	_toast("建模/贴图 Kenney CC0 · 字体 Noto Sans SC · 程序化城市与丧尸自建")


func _open_pause() -> void:
	if phase == "menu" or phase == "pick" or phase == "over":
		return
	prev_speed = time_scale
	time_scale = 0.0
	pause_panel.visible = true


func _close_pause() -> void:
	pause_panel.visible = false
	time_scale = max(1.0, prev_speed)


func _back_to_menu() -> void:
	_save_game()
	pause_panel.visible = false
	get_tree().reload_current_scene()


func _save_settings() -> void:
	var f := FileAccess.open("user://settings.json", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"bgm": bgm_vol_db, "sfx": sfx_vol_db}))
	f.close()


func _load_settings() -> void:
	if not FileAccess.file_exists("user://settings.json"):
		return
	var f := FileAccess.open("user://settings.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		return
	bgm_vol_db = float(d.get("bgm", 0.0))
	sfx_vol_db = float(d.get("sfx", 0.0))


func _build_ui() -> void:''')

open(p, 'w', encoding='utf-8').write(s)
print('menu patch ok')
