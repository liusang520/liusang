p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()
T = '\t'

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------- 1. 建造定义：加大门，加血量 ----------
R('''	"wall": {"name": "围墙", "scrap": 0, "wood": 15, "desc": "挡路、拖住丧尸"},''',
'''	"wall": {"name": "围墙", "scrap": 0, "wood": 15, "desc": "挡路、拖住丧尸", "hp": 400.0},
	"gate": {"name": "大门", "scrap": 15, "wood": 25, "desc": "厚门，自己人进出、丧尸得啃半天", "hp": 1600.0},''')

# ---------- 2. 预览变量 ----------
R('var build_choice := ""', '''var build_choice := ""
var build_rot := 0.0
var ghost: MeshInstance3D
var ghost_ring: MeshInstance3D
var ghost_ok := false
const GHOST_SIZES := {
	"tower": Vector2(3.0, 3.0),
	"wall": Vector2(6.4, 0.9),
	"gate": Vector2(6.4, 0.9),
	"farm": Vector2(6.4, 6.4),
	"depot": Vector2(4.6, 4.6),
	"lab": Vector2(4.6, 4.6),
}''')

open(p, 'w', encoding='utf-8').write(s)
print('v8 defs ok')
