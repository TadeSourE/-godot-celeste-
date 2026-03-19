extends Control

var radius: float = 0.0
var center_pos: Vector2 = Vector2.ZERO # 圆心在屏幕上的坐标
var is_transitioning: bool = false
var target_node: Node2D # 跟踪玩家节点

func _ready():
	# 确保UI不会阻挡玩家的鼠标点击
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 占满全屏，不受父节点影响
	set_anchors_preset(PRESET_FULL_RECT)

func _process(_delta):
	if is_transitioning:
		# 每一帧都实时计算玩家在屏幕上的绝对位置
		if is_instance_valid(target_node):
			# get_screen_transform() 将世界坐标转换为屏幕/视口坐标
			center_pos = target_node.get_viewport_transform() * target_node.global_position
		
		# 请求 _draw() 重新绘制
		queue_redraw()

func _draw():
	if is_transitioning:
		# 画一个黑色的实心圆
		draw_circle(center_pos, radius, Color.BLACK)

# 外部调用的过渡动画函数
func play_transition(player: Node2D, respawn_callback: Callable):
	is_transitioning = true
	target_node = player # 记录玩家节点
	
	# 初始半径为0
	radius = 0.0 
	
	var tween = create_tween()
	
	# 计算需要多大的半径才能完全遮住屏幕
	var max_radius = 80.0 
	
	# 阶段 1：黑圈死亡位置膨胀，遮住屏幕
	tween.tween_property(self, "radius", max_radius, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	
	# 阶段 2：屏幕全黑时，调用复活函数 
	tween.tween_callback(respawn_callback)
	
	# 阶段 3：黑圈定位重生位置，并缩小到 0，露出玩家
	tween.tween_property(self, "radius", 0.0, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	
	# 阶段 4：结束清理
	tween.tween_callback(func(): 
		is_transitioning = false
		target_node = null
		queue_redraw() # 最后清空画面
	)
