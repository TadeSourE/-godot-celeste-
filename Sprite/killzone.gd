extends Area2D

func _ready():
	# 将信号连接到自身
	body_entered.connect(_on_body_entered)

func _on_body_entered(body):
	# 如果碰到这个区域的是玩家（通过检测玩家脚本里有没有 die 这个函数来判断）
	if body.has_method("die"):
		body.die()
