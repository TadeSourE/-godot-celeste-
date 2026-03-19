extends ColorRect

func _ready():
	# 初始状态下把半径设为 0（完全透明）
	material.set_shader_parameter("radius", 0.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE # 防止挡住鼠标点击

func play_transition(player_screen_pos: Vector2, respawn_callback: Callable):
	# 获取屏幕尺寸和宽高比
	var viewport_size = get_viewport_rect().size
	var aspect_ratio = viewport_size.x / viewport_size.y
	
	# 将玩家的像素坐标转换为 0.0 ~ 1.0 的 UV 坐标
	var center_uv = player_screen_pos / viewport_size
	
	# 传递给 Shader
	material.set_shader_parameter("center", center_uv)
	material.set_shader_parameter("aspect_ratio", aspect_ratio)
	
	var tween = create_tween()
	
	# 1. 黑洞从玩家位置展开，覆盖全屏 (半径从 0 扩大到 1.5 足够覆盖全屏)
	# 耗时 0.3 秒，使用缓动曲线让展开更有冲击力
	tween.tween_method(set_shader_radius, 0.0, 3, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	
	# 2. 保持全黑 0.5 秒，并在此时调用玩家的重生逻辑
	tween.tween_callback(respawn_callback).set_delay(0.5)
	
	# 3. 黑洞收缩消失 (从 1.5 缩回 0)
	tween.tween_method(set_shader_radius, 1.5, 0.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func set_shader_radius(value: float):
	material.set_shader_parameter("radius", value)
