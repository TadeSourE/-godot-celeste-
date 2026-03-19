extends Line2D

@export var length: int = 6           # 头发有几个骨骼点 (越长越飘逸)
@export var follow_speed: float = 25.0 # 头发追随速度 (越大越僵硬，越小越像布料)
@export var sway_speed: float = 3.0   # 待机时的微风摆动速度
@export var sway_amount: float = 2.0  # 微风摆动幅度

@onready var player = $".."
@onready var sprite = $"../Sprite2D"

var points_history = []
var time: float = 0.0

func _ready():
	# 极其关键：将线段脱离玩家的本地坐标系！
	# 这样头发就会在世界空间中拖尾，而不是死死绑在玩家身上
	top_level = true 
	
	# 初始化所有的头发点
	for i in range(length):
		points_history.append(global_position)
		add_point(global_position)

func _physics_process(delta):
	# === 1. 开关控制 ===
	visible = player.show_hair_and_ears
	if not visible: return
	
	time += delta
	
	# === 2. 确定头发根部的位置 (绑在头上) ===
	# 假设脚底是(0,0)，头大概在Y轴偏上。你需要根据你的图微调这里！
	var head_offset = Vector2(-2 if sprite.flip_h else 2, -18) 
	points_history[0] = player.global_position + head_offset
	
	# === 3. 物理演算：后面的点追随前面的点 ===
	for i in range(1, length):
		var target_pos = points_history[i - 1]
		
		# 加上重力让头发下垂
		target_pos.y += 3.0 
		
		# 加上待机时的微风摆动效果 (使用正弦波)
		if player.velocity == Vector2.ZERO:
			target_pos.x += sin(time * sway_speed + i) * sway_amount
			
		# 使用 lerp (线性插值) 让当前点平滑移动到目标位置
		points_history[i] = points_history[i].lerp(target_pos, follow_speed * delta)
	
	# === 4. 将计算好的位置应用到 Line2D 上 ===
	for i in range(length):
		set_point_position(i, points_history[i])
