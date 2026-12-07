extends SceneTree
func _init():
	var s = load("res://scripts/main.gd")
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	# 直接调用静态逻辑不行，改用独立复制绘制函数
	img.save_png("user://dummy.png")
	quit()
