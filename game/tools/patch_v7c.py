p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------------- 6. 到楼/离楼：进出状态与产出计数 ----------------
R('''				else:
					if st == "goto":
						var bd2: Dictionary = s.get_meta("bld", {})
						if bd2.is_empty():
							s.set_meta("state", "idle")
						else:
							s.set_meta("state", "work")
					else:
						s.set_meta("state", "idle")''',
'''				else:
					if st == "goto":
						var bd2: Dictionary = s.get_meta("bld", {})
						if bd2.is_empty():
							s.set_meta("state", "idle")
						else:
							s.set_meta("state", "work")
							if not bool(s.get_meta("counted", false)):
								bd2["workers"] = int(bd2["workers"]) + 1
								s.set_meta("counted", true)
							_set_inside(s, true)
					else:
						s.set_meta("state", "idle")
						_set_inside(s, false)''')

R('''		elif st == "work":''','''		elif st == "guard":
			pass
		elif st == "work":''')

# 步枪加成
R('''						tgt["hp"] -= UNIT_DMG * mult
						ammo = max(0, ammo - 1)
						cd = UNIT_CD''',
'''						var wm := 1.0
						var wcd := UNIT_CD
						if squad_weapon[_unit_squad(s)] == "步枪":
							wm = 1.35
							wcd = UNIT_CD * 0.82
						tgt["hp"] -= UNIT_DMG * mult * wm
						ammo = max(0, ammo - 1)
						cd = wcd''')

# 移动指令里离楼
R('''		u.set_meta("dest", p)
		u.set_meta("bld", {})
		u.set_meta("state", "move")
		k += 1''',
'''		u.set_meta("dest", p)
		if bool(u.get_meta("inside", false)):
			var ob: Dictionary = u.get_meta("bld", {})
			if not ob.is_empty() and bool(u.get_meta("counted", false)):
				ob["workers"] = max(0, int(ob["workers"]) - 1)
			_set_inside(u, false)
			u.set_meta("counted", false)
		u.set_meta("bld", {})
		u.set_meta("state", "move")
		k += 1''')

# 工人指派标记
R('''	pick.set_meta("bld", b)
	pick.set_meta("state", "goto")''',
'''	pick.set_meta("bld", b)
	pick.set_meta("counted", true)
	pick.set_meta("state", "goto")''')

# 召回时清 inside
R('''				if ub == b:
					u.set_meta("bld", {})
					u.set_meta("state", "return")''','''				if ub == b:
					_set_inside(u, false)
					u.set_meta("counted", false)
					u.set_meta("bld", {})
					u.set_meta("state", "return")''')

open(p, 'w', encoding='utf-8').write(s)
print('v7 part3 ok')
