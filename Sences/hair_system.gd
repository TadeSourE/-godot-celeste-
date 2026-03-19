extends CanvasGroup

@export_group("头发外观")
@export var amount: int = 6                # 头发节数
@export var startRadius: float = 6.0       # 发根半径 (像素)
@export var endRadius: float = 2.0         # 发尾半径
@export var col: Color = Color("19cce6")   # 星见雅的发色

@export_group("头发物理")
@export var follow_speed: float = 20.0     # 追随速度 (越大越短，越小越飘)
@export var gravity: Vector2 = Vector2(-80, 40) # 常态斜飘风力 (X向左吹，Y向下坠)
@export var head_offset: Vector2 = Vector2(0, -12)

@onready var player = get_parent()
@onready var sprite = $"../AnimatedSprite2D"

var points: Array[Vector2]
var C: Array[Color]

func _ready():
	top_level = true
	
	# 初始化数组
	for i in range(amount):
		# 初始全部放在出生点，防止屏幕拉丝
		points.push_back(player.global_position) 
		
	# 多边形需要 4 个顶点的颜色，所以初始化 4 个
	for i in range(4):
		C.push_back(col)

func _physics_process(delta):
	# === 1. 开关控制 ===
	if "show_hair_and_ears" in player:
		visible = player.show_hair_and_ears
		if not visible: return
	
	# === 2. 追踪发根位置 ===
	var current_offset = head_offset
	if sprite and sprite.flip_h: 
		current_offset.x = -current_offset.x # 转身时偏移翻转
		
	points[0] = player.global_position + current_offset
	
	# === 3. 计算风向与追随物理 ===
	var current_gravity = gravity
	if sprite and sprite.flip_h:
		current_gravity.x = -current_gravity.x # 风向随人物朝向翻转
		
	for i in range(1, amount): 
		# 目标点加上风力偏移
		var target_pos = points[i-1] + current_gravity * delta
		# 独立于帧率的平滑插值，比直接乘 k 手感更好
		points[i] = points[i].lerp(target_pos, follow_speed * delta)
		
	# 请求重新执行 _draw()
	queue_redraw()

func _draw():
	if not visible: return
	
	# 画出发根的第一个大圆
	draw_circle(points[0], startRadius, col)
	
	for i in range(1, amount):
		# 计算半径的线性缩小
		var R: float = lerp(startRadius, endRadius, float(i-1)/(amount - 1))
		var r: float = lerp(startRadius, endRadius, float(i)/(amount - 1))
		
		# 画出当前节点的圆
		draw_circle(points[i], r, col)
		
		var p1 = points[i-1]
		var p2 = points[i]
		var dir: Vector2 = (p2 - p1).normalized()
		var d = (p1 - p2).length()
		
		# 【防崩溃保护】：如果两个点距离太近，或者大圆完全包住了小圆，就不需要画缝合多边形了
		if d <= abs(R - r) or d < 0.1:
			continue
			
		# 计算两圆切线的角度 (原作者提供的神仙数学公式)
		var theta = asin(sqrt(d*d - (R-r) * (R-r)) / d)
		
		# 构造缝合多边形的 4 个顶点
		var P: Array[Vector2] = [
			points[i-1] + dir.rotated(theta) * R, 
			points[i] + dir.rotated(theta) * r, 
			points[i] + dir.rotated(-theta) * r, 
			points[i-1] + dir.rotated(-theta) * R, 
		]
		
		# 填补缝隙
		draw_polygon(P, C)
