extends CharacterBody2D

# ==========================================
# 属性配置面板
# ==========================================
@export_group("调试与表现")
@export var show_debug_ui: bool = true          # 状态测试面板开关
@export var show_raycasts: bool = true          # 射线可视化开关
@export var enable_procedural_anim: bool = true # 程序化形变(挤压拉伸)开关
@export var enable_ghost_trail: bool = true     # 冲刺残影开关
@export var show_hair_and_ears: bool = true     # 头发开关

@export_group("物理系统")
@export var gravity = 900.0             
@export var max_fall_speed = 1800.0     
@export var move_speed = 140.0          
@export var acceleration = 1000.0       
@export var friction = 1000.0           
@export var air_acceleration = 800.0    
@export var air_friction = 400.0        

@export_group("跳跃与冲刺系统")
@export var jump_force = -320.0         
@export var jump_cut = 0.5              
@export var jump_coyote_time = 0.1      
@export var jump_buffer_time = 0.1      
@export var max_dashes = 1              
@export var dash_speed = 350.0          
@export var dash_time = 0.15            

@export_group("高级机制")
@export var super_dash_speed_mult = 1.2 # 平地冲刺跳的水平台度倍率
@export var hyper_dash_speed_mult = 1.5 # Wavedash的水平速度倍率
@export var hyper_jump_force_mult = 0.8 # 斜下冲刺跳的垂直高度削弱(跳得更低更远)
@export var max_stamina = 110.0         # 最大体力值
@export var climb_speed = 70.0          # 爬墙速度

@export_group("墙壁交互判定")
@export var wall_check_distance = 6.0  # 射线的长度 (根据你的角色宽度微调，越长吸附越远)
@export var wall_slide_speed = 40.0     # 滑墙下落速度
@export var wall_jump_force = Vector2(250, -300) 
@export var wall_bounce_force = Vector2(300, -450) # 向上冲刺超级蹭墙跳力度
@export var wall_jump_lock_time = 0.15  # 墙跳后的锁定时间(关键！防止跳完立刻吸回墙上)

# 节点与状态变量

@onready var sprite = $Sprite2D

# 状态机
enum State { IDLE, RUN, JUMP, FALL, DASH, DUCK, CLIMB, WALL_SLIDE, DEATH, TRANSITION}
var current_state = State.IDLE

var jump_coyote_timer = 0.0
var jump_buffer_timer = 0.0
var was_on_floor = false
var landing_tween: Tween

var current_dashes = 1
var dash_timer = 0.0
var dash_direction = Vector2.ZERO

var current_stamina = max_stamina
var wall_normal = Vector2.ZERO # 记录墙壁的法线方向
# 记录最后接触的墙壁方向
var last_wall_normal = Vector2.ZERO 
var wall_stick_timer = 0.0 # 离开墙壁时的宽容时间 (防止稍微松手就掉下来)

var debug_label: Label
var ghost_timer: Timer

var ray_left_top: RayCast2D
var ray_left_bottom: RayCast2D
var ray_right_top: RayCast2D
var ray_right_bottom: RayCast2D

var wall_dir = 0            # 当前接触的墙壁方向: -1(左), 1(右), 0(无)
var wall_jump_timer = 0.0   # 墙跳硬直倒计时

# --- 新增：攀爬边缘状态 ---
var is_at_ledge: bool = false # 是否在平台顶部边缘（下半身碰到墙，上半身没碰到）
var is_hanging: bool = false  # 是否悬挂在墙壁下边缘（上半身碰到墙，下半身没碰到）

var spawn_position: Vector2 # 记录出生点
@onready var death_screen = $TransitionLayer/DeathScreen # 获取刚才做的转场节点

var current_room: Room = null # 记录当前所在的房间
@onready var camera = $Camera2D # 获取摄像机节点

# 生命周期

func _ready():
	current_dashes = max_dashes
	current_stamina = max_stamina
	
	if show_debug_ui: setup_debug_ui()
	setup_ghost_timer()
	var hitbox = $CollisionShape2D
	var hitbox_center = hitbox.position
	
	var half_width = 6.0 
	var half_height = 10.0 # 默认半高
	
	if hitbox.shape is RectangleShape2D:
		half_width = hitbox.shape.size.x / 2.0
		half_height = hitbox.shape.size.y / 2.0
		
	var total_ray_length = half_width + wall_check_distance
	var ray_y_offset = half_height - 2.0 # 射线靠近碰撞盒的上下边缘，往里收缩2像素防止误判

	# 左上射线
	ray_left_top = RayCast2D.new()
	ray_left_top.position = hitbox_center + Vector2(0, -ray_y_offset)
	ray_left_top.target_position = Vector2(-total_ray_length, 0)
	add_child(ray_left_top)
	
	# 左下射线
	ray_left_bottom = RayCast2D.new()
	ray_left_bottom.position = hitbox_center + Vector2(0, ray_y_offset)
	ray_left_bottom.target_position = Vector2(-total_ray_length, 0)
	add_child(ray_left_bottom)
	
	# 右上射线
	ray_right_top = RayCast2D.new()
	ray_right_top.position = hitbox_center + Vector2(0, -ray_y_offset)
	ray_right_top.target_position = Vector2(total_ray_length, 0)
	add_child(ray_right_top)
	
	# 右下射线
	ray_right_bottom = RayCast2D.new()
	ray_right_bottom.position = hitbox_center + Vector2(0, ray_y_offset)
	ray_right_bottom.target_position = Vector2(total_ray_length, 0)
	add_child(ray_right_bottom)
	
	# 记录游戏开始时玩家的位置，作为默认重生点
	spawn_position = global_position
	


func _physics_process(delta: float) -> void:
	
	var input_axis = Input.get_axis("left", "right")
	var move_input = Input.get_vector("left", "right", "up", "down").normalized()
	var is_ducking_input = Input.is_action_pressed("down")
	
	handle_timers(delta)
	check_dash_refresh() 
	update_wall_direction()
	
	# === 【新增】如果是死亡或过场转场状态，停止所有物理逻辑 ===
	if current_state in [State.DEATH, State.TRANSITION]:
		# 蔚蓝在转场时，玩家会悬浮在空中保持原样，所以这里不用加重力
		return 
	
	
	# 核心状态机流转
	match current_state:
		State.IDLE, State.RUN:
			if is_ducking_input and is_on_floor(): current_state = State.DUCK
			else:
				handle_ground_state(input_axis, delta)
				check_jump_input()
				check_dash_input(move_input)
				
		State.DUCK:
			handle_duck_state(delta)
			if not is_ducking_input: current_state = State.IDLE
			check_jump_input()
			check_dash_input(move_input)
			
		State.JUMP, State.FALL:
			handle_air_state(input_axis, delta)
			check_jump_input()
			check_dash_input(move_input)
			# 空中优先检测是否能变成滑墙或爬墙
			check_wall_state(input_axis) 
			
		State.WALL_SLIDE:
			handle_wall_slide_state(input_axis, delta)
			check_wall_jump()
			check_dash_input(move_input)
			check_wall_state(input_axis) # 随时检测是否按下了抓取键变成CLIMB
			
		State.CLIMB:
			handle_climb_state(delta)
			check_wall_jump()
			check_dash_input(move_input)
			
		State.DASH:
			handle_dash_state(delta)
			check_advanced_jump() # 检测所有进阶跳跃(包括超级蹭墙跳)
	
	move_and_slide()
	
	update_state_transitions(input_axis)
	check_landing_impact()
	
	if enable_procedural_anim: handle_squash_stretch_recovery(delta)
	else: sprite.scale = Vector2.ONE
	
	update_animation()
	if show_debug_ui: update_debug_ui()
	if show_raycasts: queue_redraw()

# ==========================================
# 高级动作机制 
# ==========================================

func check_advanced_jump():
	if jump_buffer_timer > 0:
		
		# === 1. Wall Bounce (向上冲刺超级蹭墙跳) ===
		# 只要旁边有墙，并且正在向上冲刺
		if wall_dir != 0 and dash_direction.y < -0.5:
			jump_buffer_timer = 0
			current_state = State.JUMP
			wall_jump_timer = wall_jump_lock_time # 同样施加防吸附锁
			
			# 反身大跳！
			velocity.x = -wall_dir * wall_bounce_force.x
			velocity.y = wall_bounce_force.y
			trigger_squash_stretch(0.4, 1.6)
			spawn_walk_dust()
			return # 触发完毕直接退出

		# === 2. 平地 Wavedash / Super Dash ===
		if is_on_floor():
			jump_buffer_timer = 0
			current_state = State.JUMP
			current_dashes = max_dashes
			
			if dash_direction.y > 0.5: 
				velocity.x = dash_direction.x * dash_speed * hyper_dash_speed_mult
				velocity.y = jump_force * hyper_jump_force_mult
				trigger_squash_stretch(1.5, 0.5)
			else:
				var dir = 1 if velocity.x > 0 else -1
				velocity.x = dir * dash_speed * super_dash_speed_mult
				velocity.y = jump_force
				trigger_squash_stretch(0.6, 1.4)
			spawn_walk_dust()

# ==========================================
# 表现层：震动与顿帧 (Hitstop)
# ==========================================
var shake_tween: Tween

func apply_camera_shake(intensity: float, duration: float):
	if not is_instance_valid(camera): return
	if shake_tween: shake_tween.kill()
	
	shake_tween = create_tween()
	# 快速随机偏移摄像机
	for i in range(5):
		var random_offset = Vector2(randf_range(-intensity, intensity), randf_range(-intensity, intensity))
		shake_tween.tween_property(camera, "offset", random_offset, duration / 5.0)
	# 最后归零
	shake_tween.tween_property(camera, "offset", Vector2.ZERO, 0.05)

func apply_hitstop(duration: float, time_scale: float = 0.05):
	# 将游戏全局时间变慢（几乎停止）
	Engine.time_scale = time_scale
	# 创建一个不受 time_scale 影响的定时器来恢复时间
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0

# ==========================================
# 墙壁交互系统 
# ==========================================

func update_wall_direction():
	var left_top = ray_left_top.is_colliding()
	var left_bot = ray_left_bottom.is_colliding()
	var right_top = ray_right_top.is_colliding()
	var right_bot = ray_right_bottom.is_colliding()

	# 只要上下有一根射线碰到左墙，就认为在左墙上
	if left_top or left_bot:
		wall_dir = -1
		is_at_ledge = left_bot and not left_top # 下碰上没碰 -> 到顶了
		is_hanging = left_top and not left_bot  # 上碰下没碰 -> 悬挂在底部
	# 同理判断右墙
	elif right_top or right_bot:
		wall_dir = 1
		is_at_ledge = right_bot and not right_top
		is_hanging = right_top and not right_bot
	else:
		wall_dir = 0
		is_at_ledge = false
		is_hanging = false
# 统一的墙壁状态入口
func check_wall_state(input_axis):
	# 如果处于墙跳硬直中，或者没碰到墙，或者在地面，禁止抓墙/滑墙
	if wall_jump_timer > 0 or wall_dir == 0 or is_on_floor(): 
		if current_state in [State.WALL_SLIDE, State.CLIMB]: 
			current_state = State.FALL
		return

	# 1. 爬墙 (CLIMB): 按住抓取键且有体力
	if Input.is_action_pressed("grab") and current_stamina > 0:
		current_state = State.CLIMB
		
	# 2. 滑墙 (WALL_SLIDE): 往下掉，推摇杆向墙壁方向，不按抓取键
	elif velocity.y > 0 and input_axis == wall_dir:
		current_state = State.WALL_SLIDE

# 处理滑墙逻辑 (不耗体力)
func handle_wall_slide_state(input_axis, _delta):
	sprite.flip_h = wall_dir < 0 # 统一朝向：面向墙壁
	velocity.y = wall_slide_speed 
	velocity.x = wall_dir * 10    
	
	if input_axis != wall_dir or wall_dir == 0:
		current_state = State.FALL
		
# 处理爬墙逻辑 (消耗体力)
func handle_climb_state(delta):
	sprite.flip_h = wall_dir < 0 # 统一朝向：面向墙壁
	velocity.x = wall_dir * 100 # 吸附墙壁
	
	var vertical_input = Input.get_axis("up", "down")
	
	# === 【新增】翻越平台逻辑 ===
	# 如果已经到达平台边缘 (is_at_ledge)，并且玩家还在按“上”键
	if is_at_ledge and vertical_input < 0:
		# 给一个向斜上方的推力，直接把玩家“挤”上平台
		velocity.y = -180.0 
		velocity.x = wall_dir * 120.0
		current_state = State.JUMP # 切换到跳跃状态，让物理引擎接管落地
		return
	# =========================

	if vertical_input < 0:
		current_stamina -= 45.0 * delta 
		velocity.y = vertical_input * climb_speed
	elif vertical_input > 0:
		velocity.y = vertical_input * climb_speed 
	else:
		current_stamina -= 10.0 * delta 
		velocity.y = 0 
		
	if current_stamina <= 0 or not Input.is_action_pressed("grab") or wall_dir == 0:
		current_state = State.FALL
# 执行蹬墙跳 
func check_wall_jump():
	if jump_buffer_timer > 0:
		jump_buffer_timer = 0
		current_state = State.JUMP
		current_stamina -= 25.0 
		
		# === 开启墙跳硬直锁！===
		# 在接下来的 0.15 秒内，无法再次触发 check_wall_state，也就不会被吸回去了！
		wall_jump_timer = wall_jump_lock_time 
		
		# 向反方向跳跃
		velocity.x = -wall_dir * wall_jump_force.x
		velocity.y = wall_jump_force.y
		trigger_squash_stretch(0.6, 1.4)
# ==========================================
# 基础状态逻辑
# ==========================================

func handle_ground_state(input_axis, delta):
	apply_gravity(delta)
	handle_movement(input_axis, delta, acceleration, friction)

func handle_duck_state(delta):
	apply_gravity(delta)
	# 蹲下时摩擦力极大，迅速停下
	velocity.x = move_toward(velocity.x, 0, friction * 2 * delta)

func handle_air_state(input_axis, delta):
	apply_gravity(delta)
	handle_jump_cut()
	handle_movement(input_axis, delta, air_acceleration, air_friction)

func handle_dash_state(delta):
	velocity = dash_direction * dash_speed
	dash_timer -= delta
	if dash_timer <= 0:
		# 冲刺结束，继承动量
		velocity.x *= 0.8
		if velocity.y < 0: velocity.y *= 0.5
		current_state = State.FALL if not is_on_floor() else State.IDLE

func perform_dash(move_input: Vector2):
	current_dashes -= 1
	dash_timer = dash_time
	dash_direction = move_input if move_input != Vector2.ZERO else Vector2(-1 if sprite.flip_h else 1, 0)
	current_state = State.DASH
	apply_hitstop(0.06, 0.1) # 冻结 0.06 秒
	apply_camera_shake(4.0, 0.15) # 轻微震动
	if abs(dash_direction.x) > 0.5:
		trigger_squash_stretch(1.5, 0.5)
	else:
		trigger_squash_stretch(0.5, 1.5)
# ==========================================
# 辅助检测与工具
# ==========================================

func check_jump_input():
	if jump_buffer_timer > 0 and jump_coyote_timer > 0:
		velocity.y = jump_force
		jump_buffer_timer = 0
		jump_coyote_timer = 0
		current_state = State.JUMP
		trigger_squash_stretch(0.6, 1.4)

func check_dash_input(move_input: Vector2):
	if Input.is_action_just_pressed("dash") and current_dashes > 0:
		perform_dash(move_input)

func handle_movement(input_axis, delta, accel, fric):
	if input_axis != 0:
		velocity.x = move_toward(velocity.x, input_axis * move_speed, accel * delta)
		sprite.flip_h = input_axis < 0
		
		# 在地面跑动时产生特效
		if is_on_floor() and current_state == State.RUN and randf() < 0.1:
			spawn_walk_dust()
	else:
		velocity.x = move_toward(velocity.x, 0, fric * delta)

func apply_gravity(delta):
	if not is_on_floor():
		velocity.y += gravity * delta
		velocity.y = min(velocity.y, max_fall_speed)

func handle_jump_cut():
	if Input.is_action_just_released("jump") and velocity.y < 0:
		velocity.y *= jump_cut

func update_state_transitions(input_axis):
	if current_state in [State.DASH, State.DUCK, State.CLIMB, State.WALL_SLIDE]: return 
	
	if is_on_floor():
		current_state = State.RUN if input_axis != 0 else State.IDLE
	else:
		current_state = State.JUMP if velocity.y < 0 else State.FALL

func handle_timers(delta):
	jump_coyote_timer = jump_coyote_time if is_on_floor() else jump_coyote_timer - delta	
	if Input.is_action_just_pressed("jump"): jump_buffer_timer = jump_buffer_time
	else: jump_buffer_timer -= delta
	
	# 墙跳硬直倒计时
	if wall_jump_timer > 0: wall_jump_timer -= delta

func check_dash_refresh():
	# 只要碰到地面 (甚至包括冲刺期间碰到地面)，就恢复冲刺次数和体力
	if is_on_floor():
		current_dashes = max_dashes
		current_stamina = max_stamina

func check_landing_impact():
	if not was_on_floor and is_on_floor():
		if enable_procedural_anim: play_landing_animation()
		spawn_walk_dust() # 落地也产生灰尘
	was_on_floor = is_on_floor()

# ==========================================
# 表现层：动画与残影特效
# ==========================================

func update_animation():
	if not sprite.sprite_frames: return 
	
	match current_state:
		State.IDLE: play_anim("idle")
		State.RUN: play_anim("run")
		State.DUCK: play_anim("duck")
		State.WALL_SLIDE: play_anim("wall_slide", "climb")
		State.JUMP: play_anim("jump")
		State.FALL: play_anim("fall")
		State.DASH: play_anim("dash")
		
		State.CLIMB:
			if is_hanging:
				# 播放攀爬动画作为占位，并暂停在某一帧表示悬挂
				play_anim("climb", "idle", true) 
			else:
				var is_climbing_moving = abs(velocity.y) > 5.0
				play_anim("climb", "idle", not is_climbing_moving)
func play_anim(anim_name: String, fallback: String = "idle", should_pause: bool = false):
	# 确定要播哪个动画 
	var target_anim = anim_name if sprite.sprite_frames.has_animation(anim_name) else fallback
	
	# 如果当前动画不是要播的，才调用 play
	if sprite.animation != target_anim:
		sprite.play(target_anim)
	
	#如果需要它暂停
	if should_pause:
		sprite.pause() # 暂停在当前帧
	else:
		# 如果本来是暂停的，现在需要动了，就恢复播放
		if not sprite.is_playing():
			sprite.play()
# 提取出的通用形变触发器
func trigger_squash_stretch(x_scale, y_scale):
	if not enable_procedural_anim: return
	if landing_tween: landing_tween.kill()
	sprite.scale = Vector2(x_scale, y_scale)

func handle_squash_stretch_recovery(delta):
	if landing_tween and landing_tween.is_running(): return
	if current_state == State.DASH: return 
	
	if not is_on_floor():
		var target_scale = Vector2.ONE
		if abs(velocity.y) < 100: target_scale = Vector2(1.15, 0.85)
		else:
			var stretch = clamp(abs(velocity.y) * 0.0005, 0.0, 0.4)
			target_scale = Vector2(1.0 - stretch, 1.0 + stretch)
		sprite.scale = lerp(sprite.scale, target_scale, 10 * delta)
	else:
		sprite.scale = sprite.scale.move_toward(Vector2.ONE, 4.0 * delta)

func play_landing_animation():
	landing_tween = create_tween()
	landing_tween.tween_property(sprite, "scale", Vector2(1.4, 0.6), 0.05).set_trans(Tween.TRANS_SINE)
	landing_tween.tween_property(sprite, "scale", Vector2(0.85, 1.15), 0.08)
	landing_tween.tween_property(sprite, "scale", Vector2.ONE, 0.1)

# --- 残影系统 ---
func setup_ghost_timer():
	ghost_timer = Timer.new()
	ghost_timer.wait_time = 0.05 # 每 0.05 秒生成一个残影
	ghost_timer.timeout.connect(spawn_ghost_trail)
	add_child(ghost_timer)
	ghost_timer.start()

func spawn_ghost_trail():
	if not enable_ghost_trail or current_state != State.DASH: return
	
	var ghost = AnimatedSprite2D.new()
	ghost.sprite_frames = sprite.sprite_frames
	ghost.animation = sprite.animation
	ghost.frame = sprite.frame
	# 确保位置精准对齐贴图
	ghost.global_position = sprite.global_position 
	ghost.scale = sprite.scale
	ghost.flip_h = sprite.flip_h
	ghost.centered = sprite.centered
	ghost.offset = sprite.offset
	
	ghost.modulate = Color(0.2, 0.8, 1.0, 0.6)
	
	# === 【核心修复】 ===
	ghost.top_level = true  # 脱离玩家坐标系，留在它生成时的绝对世界位置！
	ghost.z_index = -1      # 保证残影画在玩家身体的下层
	add_child(ghost)        # 直接作为子节点加给玩家！绝不会报错错位！
	
	var tween = create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.3)
	tween.tween_callback(ghost.queue_free)

#占位：灰尘粒子系统
func spawn_walk_dust():
	# 这里后续可以实例化一个 GPUParticles2D 或 AnimatedSprite2D 播放灰尘动画
	# 目前只作为接口预留
	pass

# ==========================================
# 调试 UI 系统 (可视化)
# ==========================================
func setup_debug_ui():
	var canvas = CanvasLayer.new()
	add_child(canvas)
	debug_label = Label.new()
	debug_label.add_theme_font_size_override("font_size", 16)
	debug_label.add_theme_color_override("font_outline_color", Color.BLACK)
	debug_label.add_theme_constant_override("outline_size", 4)
	debug_label.position = Vector2(10, 10)
	canvas.add_child(debug_label)

func _draw():
	if not show_raycasts or not is_instance_valid(ray_left_top): 
		return

	var line_width = 2.0
	var start_pos = $CollisionShape2D.position 
	
	# 绘制4根射线
	var rays = [ray_left_top, ray_left_bottom, ray_right_top, ray_right_bottom]
	for ray in rays:
		var color = Color(1, 0, 0, 1) if ray.is_colliding() else Color(0, 1, 0, 0.5)
		# 注意：ray.position 已经是相对于碰撞盒的偏移了
		draw_line(ray.position, ray.position + ray.target_position, color, line_width)

func update_debug_ui():
	if not debug_label: return
	var state_string = State.keys()[current_state]
	
	var text = "【状态检测面板】\n"
	text += "状态 (State): %s\n" % state_string
	text += "冲刺 (Dashes): %d / %d\n" % [current_dashes, max_dashes]
	text += "体力 (Stamina): %.1f / %.1f\n" % [current_stamina, max_stamina]
	text += "速度 (Velocity): X: %.1f | Y: %.1f\n" % [velocity.x, velocity.y]
	
	debug_label.text = text
	
	
func die():
	# 防止重复触发死亡
	if current_state == State.DEATH: return
	
	current_state = State.DEATH
	velocity = Vector2.ZERO # 瞬间清空物理动量
	
	if landing_tween: landing_tween.kill() # 停掉形变动画
	sprite.scale = Vector2.ONE
	
	# 1. 触发强烈震动和顿帧 (Hitstop & Shake)
	apply_hitstop(0.1, 0.0) 
	apply_camera_shake(12.0, 0.3)
	
	# 2. 计算反向击退方向
	var bounce_dir = -velocity.normalized()
	# 如果玩家是站着不动被刺死，或者在地面上，默认向斜上方弹
	if bounce_dir == Vector2.ZERO or is_on_floor():
		bounce_dir = Vector2(-1 if sprite.flip_h else 1, -1).normalized()
	
	# 3. 使用 Tween 实现“弹开一小段距离然后悬停”的效果
	var knockback_distance = 25.0 # 弹开的距离 (像素，可根据手感微调)
	var target_pos = global_position + bounce_dir * knockback_distance
	
	var death_tween = create_tween()
	# 在 0.2 秒内弹到目标位置，使用 EASE_OUT 让它有迅速弹开然后减速停滞的打击感
	death_tween.tween_property(self, "global_position", target_pos, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	
	# 4. 播放死亡动画 (假设你的动画叫 "death")
	play_anim("death", "idle") 
	
	# 5. 等待 0.8 秒（在 1秒 的动画快播完时触发黑屏蒙版）
	await get_tree().create_timer(0.8).timeout
	
	# 6. 触发全屏蒙版动画 (传入当前玩家在屏幕上的位置)
	var screen_pos = get_global_transform_with_canvas().origin
	death_screen.play_transition(screen_pos, Callable(self, "respawn"))

func respawn():
	# 重置坐标到初始点
	global_position = spawn_position
	
	# 重置所有状态和资源
	current_state = State.IDLE
	velocity = Vector2.ZERO
	current_dashes = max_dashes
	current_stamina = max_stamina
	jump_buffer_timer = 0
	wall_jump_timer = 0
	
	# 可以选择重置朝向
	sprite.flip_h = false

# ==========================================
# 房间切换系统
# ==========================================
func change_room(new_room: Room):
	# 如果还是在当前房间，不触发
	if current_room == new_room: return
	
	current_room = new_room
	
	# 1. 更新玩家的重生点为刚进入新房间的位置
	#spawn_position = global_position
	
	# 2. 进入转场“冻结”状态
	var prev_state = current_state # 记录切屏前的状态 
	current_state = State.TRANSITION
	
	# 为了防止停在物理边界上反复横跳，给一个极微小的推力，推入新房间
	var push_dir = (new_room.global_position - global_position).normalized()
	global_position += push_dir * 5.0 
	
	# 更新摄像机的限制边界
	camera.limit_left = new_room.limit_left
	camera.limit_right = new_room.limit_right
	camera.limit_top = new_room.limit_top
	camera.limit_bottom = new_room.limit_bottom
	
	# 4. “顿一下”：等待 0.2 秒。在这 0.2 秒内，由于我们开启了 Camera 的平滑，
	# 摄像机会快速滑动到新房间的正确位置，而玩家处于冻结状态。
	await get_tree().create_timer(0.5).timeout
	
	# 5. 恢复游戏状态，继续物理运算
	current_state = prev_state
	
	
	
	
	
	
	
	


func _on_陷阱探测器_body_entered(body: Node2D) -> void:
	die() # Replace with function body.
