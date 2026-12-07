p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()

def rep(old, new):
    global s
    assert old in s, old[:70]
    s = s.replace(old, new, 1)

# 变量声明
rep('var bld_panel: PanelContainer',
    'var bld_panel: PanelContainer\nvar build_palette: PanelContainer')

# 顶栏资源
rep('''	lbl_res.text = "人力 %d  废料 %d  食物 %d  弹药 %d  药品 %d" % [survivors.size(), scrap, food, ammo, med]''',
'''	lbl_res.text = "人力 %d  废料 %d  木料 %d  食物 %d  弹药 %d  药品 %d  研究 %d/100" % [survivors.size(), scrap, wood, food, ammo, med, int(tech)]''')

# 底部加建造按钮
rep('''	bar.add_child(_make_btn("修墙  %d 废料" % REPAIR_COST, func(): _repair()))''',
'''	bar.add_child(_make_btn("修墙  %d 废料" % REPAIR_COST, func(): _repair()))
	bar.add_child(_make_btn("建造", func(): _toggle_palette()))''')

# 建造面板
rep('''	# ---------------- 结束面板 ----------------''',
'''	# ---------------- 建造面板 ----------------
	build_palette = PanelContainer.new()
	build_palette.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	build_palette.offset_left = -300
	build_palette.offset_right = 300
	build_palette.offset_top = -330
	build_palette.offset_bottom = -140
	build_palette.add_theme_stylebox_override("panel", _panel_style(0.97))
	build_palette.visible = false
	root.add_child(build_palette)

	var bp := VBoxContainer.new()
	bp.add_theme_constant_override("separation", 6)
	build_palette.add_child(bp)
	var bpt := Label.new()
	bpt.text = "建造 · 选一项再点地面"
	bpt.add_theme_font_size_override("font_size", 18)
	bpt.add_theme_color_override("font_color", Color(0.9, 0.95, 0.72))
	bp.add_child(bpt)
	for k in BUILD_DEFS.keys():
		var d: Dictionary = BUILD_DEFS[k]
		var cost := ""
		if int(d["scrap"]) > 0:
			cost += " %d 废料" % int(d["scrap"])
		if int(d["wood"]) > 0:
			cost += " %d 木料" % int(d["wood"])
		var row := _small_btn("%s   %s" % [d["name"], cost.strip_edges()], func(): _start_build(k), 560, 40)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.tooltip_text = str(d["desc"])
		row.text = "%s   %s      %s" % [d["name"], cost.strip_edges(), d["desc"]]
		bp.add_child(row)

	# ---------------- 结束面板 ----------------''')

# 存档
rep('''		"med": med,
		"hp": camp_hp,''',
'''		"med": med,
		"wood": wood,
		"tech": tech,
		"hp": camp_hp,''')
rep('''		"towers": tw,
	}''','''		"towers": tw,
		"structures": st_list,
	}''')
rep('''	var tw: Array = []''','''	var tw: Array = []
	var st_list: Array = []
	for st in structures:
		st_list.append([str(st["type"]), st["node"].position.x, st["node"].position.z])''')

# 读档
rep('''	med = int(data.get("med", 6))''','''	med = int(data.get("med", 6))
	wood = int(data.get("wood", 40))
	tech = float(data.get("tech", 0.0))''')
rep('''	for p in data.get("towers", []):
		_build_tower_at(float(p[0]), float(p[1]))''','''	for p in data.get("towers", []):
		_build_tower_at(float(p[0]), float(p[1]))
	for st in data.get("structures", []):
		_make_structure(str(st[0]), float(st[1]), float(st[2]))''')

# 胜利
rep('''func _restart() -> void:''','''func _victory() -> void:
	has_won = true
	phase = "over"
	_clear_save()
	over_panel.visible = true
	var t: Label = over_panel.get_node("OverText")
	t.text = "疫苗研制成功\\n无感染区守住了 · 第 %d 天" % day
	_play_sfx(SFX_BUILD, 0.0)


func _restart() -> void:''')

open(p, 'w', encoding='utf-8').write(s)
print('v6 ui ok')
