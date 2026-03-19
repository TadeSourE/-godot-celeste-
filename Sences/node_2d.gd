extends Node2D

@export_group("头发外观")
@export var amount: int = 6                # 头发节数
@export var startRadius: float = 6.0       # 发根半径 (像素)
@export var endRadius: float = 2.0         # 发尾半径
@export var hair_color: Color = Color("19cce6") # 你的发色
@export var outline_color: Color = Color(0, 0, 0, 1) # 纯黑描边色
@export var outline_width: float = 1.0     # 描边宽度(像素)

@export_group("头发物理")
@export var follow_speed: float = 20.0     # 追随速度 (越大越僵硬)
@export var gravity: Vector2 = Vector2(-80, 40) # 常态斜飘风力 (X向左吹，Y向下)
@export var head_offset: Vector2 = Vector2(0, -12)

@onready var player = get_parent()
@onready var sprite = $"../Sprite2D" 

var points: Array[Vector2] = []

func _ready():
	top_level = true # 关键：脱离角色本地坐标系
	
	# 初始化数组，把所有的点先放在角色当前坐标
	for i in range(amount):
		points.push_back(player.global_position)

func _physics_process(delta):
	# === 1. 开关控制 ===
	if "show_hair_and_ears" in player:
		visible = player.show_hair_and_ears
		if not visible: return
	
	# === 2. 追踪发根位置 ===
	var current_offset = head_offset
	if sprite and sprite.flip_h: 
		current_offset.x = -current_offset.x # 转身时偏移翻转
		
	# 强制绑死第0个点在头上
	points[0] = player.global_position + current_offset
	
	# === 3. 计算风向与追随物理 ===
	var current_gravity = gravity
	if sprite and sprite.flip_h:
		current_gravity.x = -current_gravity.x # 风向随人物朝向翻转
		
	for i in range(1, amount): 
		# 【修改】这里用 lerp，物理表现比 k 更稳定，不会因为帧率波动拉丝
		var target_pos = points[i-1] + current_gravity * delta
		points[i] = points[i].lerp(target_pos, follow_speed * delta)
		
	# 每一帧请求重新执行 _draw()
	queue_redraw()

func _draw():
	if not visible or points.size() < 2: return
	
	# 【核心神技：双层渲染】
	# 第 1 层：先画粗一圈的纯黑色，作为描边底色！
	draw_hair_chain(outline_color, outline_width)
	
	# 第 2 层：再画正常粗细的青色，直接盖在黑色的正中间！
	draw_hair_chain(hair_color, 0.0)

# 封装好的多边形缝合绘图核心
func draw_hair_chain(color: Color, extra_radius: float):
	# 计算带有描边加成的实际起止半径
	var actual_start = startRadius + extra_radius
	var actual_end = endRadius + extra_radius
	
	# 画出发根的第一个圆
	draw_circle(points[0], actual_start, color)
	
	for i in range(1, amount):
		var R: float = lerp(actual_start, actual_end, float(i-1)/(amount - 1))
		var r: float = lerp(actual_start, actual_end, float(i)/(amount - 1))
		
		# 画出当前的圆
		draw_circle(points[i], r, color)
		
		# 准备缝合缝隙
		var p1 = points[i-1]
		var p2 = points[i]
		var dir: Vector2 = (p2 - p1).normalized()
		var d = (p1 - p2).length()
		
		# 【极重要的防崩溃判定】
		# 如果两个点挤在一起，大圆完全包住了小圆，算出来的 theta 就会变成 NaN (非数字)。
		# 如果传了 NaN 给画图函数，整个节点的画图都会瞬间崩溃消失！
		if d <= abs(R - r) or d < 0.01:
			continue
			
		# 神仙级切线公式
		var theta = asin(sqrt(d*d - (R-r) * (R-r)) / d)
		
		# 构造缝合多边形
		var P: PackedVector2Array = [
			p1 + dir.rotated(theta) * R, 
			p2 + dir.rotated(theta) * r, 
			p2 + dir.rotated(-theta) * r, 
			p1 + dir.rotated(-theta) * R, 
		]
		
		# 填补两圆之间的缝隙 (由于需要传 PackedColorArray，我们现场生成)
		draw_polygon(P, PackedColorArray([color, color, color, color]))
