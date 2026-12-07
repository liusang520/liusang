p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()
T = '\t'

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------------- 变量 ----------------
R('var btn_cancel_build: Button', '''var btn_cancel_build: Button
var st_panel: PanelContainer
var st_title: Label
var st_info: Label
var st_crew: Label
var st_row_worker: HBoxContainer
var st_btn_repair: Button
var st_btn_demolish: Button
var st_btn_weapon: Button
var st_btn_convert: Button
var focus_struct: Dictionary = {}
var focus_tower: Dictionary = {}''')

# ---------------- 面板 UI（插在建筑面板 hint 之后） ----------------
R(T+'bv.add_child(hint)',
T+'bv.add_child(hint)\n\n'
+T+'# ---------------- 结构面板（哨塔 / 农场 / 围墙…）----------------\n'
+T+'st_panel = PanelContainer.new()\n'
+T+'st_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)\n'
+T+'st_panel.offset_left = -330\n'
+T+'st_panel.offset_right = -8\n'
+T+'st_panel.offset_top = 58\n'
+T+'st_panel.offset_bottom = 430\n'
+T+'st_panel.add_theme_stylebox_override("panel", _panel_style(0.95))\n'
+T+'st_panel.visible = false\n'
+T+'root.add_child(st_panel)\n'
+T+'var sv := VBoxContainer.new()\n'
+T+'sv.add_theme_constant_override("separation", 8)\n'
+T+'st_panel.add_child(sv)\n'
+T+'var sh := HBoxContainer.new()\n'
+T+'sv.add_child(sh)\n'
+T+'st_title = Label.new()\n'
+T+'st_title.text = "哨塔"\n'
+T+'st_title.add_theme_font_size_override("font_size", 22)\n'
+T+'st_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL\n'
+T+'sh.add_child(st_title)\n'
+T+'sh.add_child(_small_btn("✕", func(): _close_struct(), 40, 34))\n'
+T+'st_info = Label.new()\n'
+T+'st_info.add_theme_font_size_override("font_size", 15)\n'
+T+'st_info.add_theme_color_override("font_color", Color(0.78, 0.85, 0.78))\n'
+T+'st_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART\n'
+T+'sv.add_child(st_info)\n'
+T+'st_crew = Label.new()\n'
+T+'st_crew.add_theme_font_size_override("font_size", 16)\n'
+T+'sv.add_child(st_crew)\n'
+T+'st_row_worker = HBoxContainer.new()\n'
+T+'st_row_worker.add_theme_constant_override("separation", 6)\n'
+T+'sv.add_child(st_row_worker)\n'
+T+'st_row_worker.add_child(_small_btn("+ 派人", func(): _struct_add_worker(), 100, 36))\n'
+T+'st_row_worker.add_child(_small_btn("− 撤人", func(): _struct_remove_worker(), 100, 36))\n'
+T+'st_row_worker.add_child(_small_btn("全撤", func(): _struct_clear_workers(), 90, 36))\n'
+T+'var st_ar := HBoxContainer.new()\n'
+T+'st_ar.add_theme_constant_override("separation", 6)\n'
+T+'sv.add_child(st_ar)\n'
+T+'st_btn_weapon = _small_btn("换武器", func(): _struct_weapon(), 100, 36)\n'
+T+'st_ar.add_child(st_btn_weapon)\n'
+T+'st_btn_convert = _small_btn("改农田", func(): _struct_convert(), 100, 36)\n'
+T+'st_ar.add_child(st_btn_convert)\n'
+T+'st_btn_repair = _small_btn("维修", func(): _struct_repair(), 100, 36)\n'
+T+'st_ar.add_child(st_btn_repair)\n'
+T+'st_btn_demolish = _small_btn("拆除", func(): _struct_demolish(), 100, 36)\n'
+T+'st_ar.add_child(st_btn_demolish)\n'
+T+'var st_hint := Label.new()\n'
+T+'st_hint.text = "哨塔派人越多火力越猛；农场/仓库/研究台派人越多产出越高"\n'
+T+'st_hint.add_theme_font_size_override("font_size", 13)\n'
+T+'st_hint.add_theme_color_override("font_color", Color(0.6, 0.68, 0.62))\n'
+T+'st_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART\n'
+T+'sv.add_child(st_hint)')

open(p, 'w', encoding='utf-8').write(s)
print('struct panel ui ok')
