extends CharacterBody2D

#移动组件
@export var move_speed : float = 100.0  #移动速度
@export var acceleration : float = 10.0   #起动加速度
@export var deceleration : float = 15.0   #停止减速度
#跳跃组件
@export var gravity : float = 1800.0   #重力  管控降落速度
@export var jump_rise_power_max : float = -300.0  #起始最大跳跃力 
@export var jump_rise_decay_rate : float = 2.0  # 升力衰减速率
@export var jump_fall_gravity_multiplier : float = 1.0 # 下降阶段重力倍数
@export var jump_max_rise_time : float = 0.5 #按住跳跃最大时间
#内部变量
var horizontal_input: float = 0.0  #水平输入轴  在这里进行向左向右移动的输入  -1向左  1向右  0不动
var is_facing_right: bool = true  # 角色朝向  默认朝右
var is_jumping : bool = false  #是否在跳跃
var jump_rise_timer : float = 0.0 #跳跃键按住计时

func _physics_process(delta: float) -> void:   #核心生命周期
	get_player_input()  #获取玩家输入
	calculate_movement_speed(delta) #计算移动速度
	apply_gravity(delta) #应用重力系统  下落
	handle_jump() #处理是否跳跃
	jump_rise_decay(delta)  #升力衰减逻辑
	move_and_slide() #玩家移动
	flip_player_facing() #处理移动时朝向

#模块化
#实现移动输入
func get_player_input() -> void :
	#通过get_axis获取正负输入，先负后正 兼容手柄
	horizontal_input = Input.get_axis("left","right")
	if horizontal_input != 0 and is_on_floor():  # 死区：避免轻微输入误触发
	# 直接判断当前播放的动画是否不是"run"，是则播放
		$AnimatedSprite2D.play("run")
	# 2. 无水平输入（静止）→ 播放闲置动画
	else:
		if is_on_floor():
			$AnimatedSprite2D.play("Idle")
#实现平滑加减速
func calculate_movement_speed(delta: float) -> void :
	#计算加速度
	var target_speed: float = horizontal_input * move_speed #计算最大速度  输入x最大速度
	#决定加速度正负
	var speed_multiplier: float = acceleration #默认加速 
	if horizontal_input == 0:   #当不输入时减速
		speed_multiplier = deceleration
	#通过lerp完成平滑加减速
	velocity.x = lerp(velocity.x,target_speed, delta*speed_multiplier)

#实现重力
func apply_gravity(delta : float) -> void :
	#判断不在地板上时 施加重力
	if not is_on_floor() :
		if is_jumping :#跳跃时减弱重力
			velocity.y += gravity * 0.4 * delta
		else :#跳跃结束时加速下降
			velocity.y += gravity * jump_fall_gravity_multiplier * delta
	else :#在地面时重置状态
		velocity.y = 0.1 #重置地面垂直速度
		is_jumping = false 
		jump_rise_timer = 0.0
#处理是否跳跃
func handle_jump() -> void : 
	#is_action_just_pressed来处理非长按跳跃
	if Input.is_action_just_pressed("jump") and is_on_floor():
		is_jumping = true  #转为标记跳跃中
		jump_rise_timer = 0.0 #重置跳跃计时器
		# 初始施加最大升力
		velocity.y = jump_rise_power_max
		$AnimatedSprite2D.play("jump")
	if Input.is_action_just_released("jump") and is_jumping:
		is_jumping = false #取消跳跃标记
		velocity.y = max(velocity.y, -100.0) # 给一个小的下坠初速度
#升力衰减逻辑
func jump_rise_decay(delta : float) -> void :
	if not is_jumping:
		return  # 非跳跃状态，直接返回
	#跳跃时间累加器
	jump_rise_timer += delta
	#上升阶段
	var current_rise_power = jump_rise_power_max * (1 - jump_rise_timer * jump_rise_decay_rate)
	 #施加衰减后的升力
	velocity.y += current_rise_power * delta * 0.7
	if jump_rise_timer >= jump_max_rise_time or velocity.y >= 0:
		is_jumping = false  
#实现角色翻转
func flip_player_facing() -> void :
	#如果输入朝左角色朝右
	if horizontal_input < 0 and is_facing_right:
		$AnimatedSprite2D.flip_h = true  # 翻转动画的水平方向
		is_facing_right = false
	#如果输入朝右角色朝左
	elif horizontal_input > 0 and not is_facing_right:
		$AnimatedSprite2D.flip_h = false
		is_facing_right = true 













	 
