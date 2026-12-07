p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------------- 1. 队伍数据 ----------------
R('var squads: Array = [[], [], []]',
'''var squads: Array = [[], [], [], [], []]
var squad_weapon: Array = ["手枪", "手枪", "手枪", "手枪", "手枪"]
var squad_order: Array = ["待命", "待命", "待命", "待命", "待命"]
var sel_squad := -1
const SQUAD_MAX := 4
const SQUAD_LETTERS := ["A", "B", "C", "D", "E"]''')

# ---------------- 2. 入队规则：先填满 A，再 B… ----------------
R('''	var si := 0
	for i in range(3):
		if squads[i].size() < squads[si].size():
			si = i
	squads[si].append(s)''',
'''	var si := 0
	var most := -1
	for i in range(squads.size()):
		si = i
		if squads[i].size() < SQUAD_MAX and squads[i].size() > most:
			most = squads[i].size()
			si = i
	squads[si].append(s)
	s.set_meta("squad", si)
	s.set_meta("inside", false)''')

# ---------------- 3. 丧尸只咬留在外面的人 ----------------
R('		var tgt := _nearest_unit(n.position, 30.0)',
'		var tgt := _nearest_field_unit(n.position, 30.0)')

R('''	if tgt != null and dist < 2.1:''',
'''	if tgt != null and dist < 2.1 and not bool(tgt.get_meta("inside", false)):''')

# ---------------- 4. 室内开火加成 ----------------
R('''					var tgt := _nearest_zombie(s.position, UNIT_RANGE)
					if not tgt.is_empty():
						tgt["hp"] -= UNIT_DMG
						ammo = max(0, ammo - 1)
						cd = UNIT_CD''',
'''					var tgt := _nearest_zombie(s.position, UNIT_RANGE)
					if not tgt.is_empty():
						var mult := 1.0
						if bool(s.get_meta("inside", false)):
							mult = 1.5
							var bb: Dictionary = s.get_meta("bld", {})
							if not bb.is_empty():
								mult *= _squad_cross(bb, s)
						tgt["hp"] -= UNIT_DMG * mult
						ammo = max(0, ammo - 1)
						cd = UNIT_CD''')

open(p, 'w', encoding='utf-8').write(s)
print('v7 part1 ok')
