p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()
T = '\t'

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------- 4. _make_structure：旋转 + 血量 + 大门造型 ----------
R('func _make_structure(kind: String, x: float, z: float) -> void:',
  'func _make_structure(kind: String, x: float, z: float, rot := 0.0) -> void:')
R('''	var n := Node3D.new()
	n.position = Vector3(x, 0, z)
	world_root.add_child(n)
	if kind == "tower":''','''	var n := Node3D.new()
	n.position = Vector3(x, 0, z)
	n.rotation.y = rot
	world_root.add_child(n)
	if kind == "tower":''')

# 大门造型 + 血量记录
R('''	if kind == "wall":
		box(n, Vector3(6.4, 1.9, 0.7), Vector3(0, 0.95, 0), Color(0.42, 0.3, 0.2))''',
'''	if kind == "gate":
		box(n, Vector3(6.4, 2.6, 0.9), Vector3(0, 1.3, 0), Color(0.36, 0.26, 0.18))
		box(n, Vector3(0.9, 3.4, 1.1), Vector3(-3.0, 1.7, 0), Color(0.3, 0.2, 0.13))
		box(n, Vector3(0.9, 3.4, 1.1), Vector3(3.0, 1.7, 0), Color(0.3, 0.2, 0.13))
		box(n, Vector3(2.0, 0.5, 0.25), Vector3(0, 2.9, -0.55), Color(0.85, 0.7, 0.3), 0.4)
		structures.append({"node": n, "type": "gate", "hp": 1600.0, "max": 1600.0})
		return
	if kind == "wall":
		box(n, Vector3(6.4, 1.9, 0.7), Vector3(0, 0.95, 0), Color(0.42, 0.3, 0.2))''')

R('''	structures.append({"node": n, "type": kind})''',
'''	if kind == "wall":
		structures.append({"node": n, "type": kind, "hp": 400.0, "max": 400.0})
	else:
		structures.append({"node": n, "type": kind})''')

# ---------- 5. 拖拽时移动预览，不拖动镜头 ----------
R(T*3+'else:\n'+T*4+'touch_time += 0.0\n'+T*4+'var rel: Vector2 = event.relative\n'+T*4+'if rel.length() > 2.0:\n'+T*5+'dragging = true\n'+T*4+'if build_mode and build_choice != "":\n'+T*5+'_ghost_at(_screen_to_world(event.position))\n'+T*4+'else:\n'+T*5+'cam_target.x -= rel.x * cam_dist * 0.0016\n'+T*5+'cam_target.z -= rel.y * cam_dist * 0.0016\n'+T*5+'cam_target.x = clamp(cam_target.x, -52.0, 52.0)\n'+T*5+'cam_target.z = clamp(cam_target.z, -52.0, 52.0)\n'+T*5+'_update_camera()',\nT*3+'else:\n'+T*4+'touch_time += 0.0\n'+T*4+'var rel: Vector2 = event.relative\n'+T*4+'if rel.length() > 2.0:\n'+T*5+'dragging = true\n'+T*4+'if build_mode and build_choice != "":\n'+T*5+'_ghost_at(_screen_to_world(event.position))\n'+T*4+'else:\n'+T*5+'cam_target.x -= rel.x * cam_dist * 0.0016\n'+T*5+'cam_target.z -= rel.y * cam_dist * 0.0016\n'+T*5+'cam_target.x = clamp(cam_target.x, -52.0, 52.0)\n'+T*5+'cam_target.z = clamp(cam_target.z, -52.0, 52.0)\n'+T*5+'_update_camera()')

open(p, 'w', encoding='utf-8').write(s)
print('v8 c ok')
