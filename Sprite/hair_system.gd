extends Node2D

@export_group("头发外观")
@export var hair_texture: Texture2D # 必须是：内部纯白，外部一圈黑边的实心圆！
@export var node_count: int = 6       # 【修改】增加节点数量，让头发更长更连贯
@export var base_scale: float = 1.0   
@export var end_scale: float = 0.3    # 发尾更尖
@export var hair_color: Color = Color(0.1, 0.8, 0.9) # 星见雅青蓝色

@export_group("头发物理")
# 【核心修改】大幅降低追随速度，让重力/风力能真正拉开头发！
@export var follow_speed: float = 18.0 
# 【核心修改】增大常态斜飘的力度 (X是风，Y是下垂)
@export var gravity: Vector2 = Vector2(-120, 80) 
@export var head_offset: Vector2 = Vector2(0, -12)

@onready var player = get_parent()
@onready var sprite = $"../Sprite2D"

var hair_nodes: Array[Sprite2D] = []
var points: Array[Vector2] = []

func _ready():
	top_level = true # 极其重要：脱离父节点坐标系
	
	if not hair_texture:
		push_error("请放入 hair_texture！")
		return

	# 动态生成头发节点
	for i in range(node_count):
		var node = Sprite2D.new()
		node.texture = hair_texture
		node.modulate = hair_color 
		
		var t = float(i) / float(node_count - 1) if node_count > 1 else 0.0
		var current_scale = lerp(base_scale, end_scale, t)
		node.scale = Vector2(current_scale, current_scale)
		
		# 【解决内部黑边的核心 1】：
		# 让发根(i=0)的 z_index 最高(0)，发尾(i=5)的 z_index 最低(-5)。
		# 这样前面的大圆会**盖住**后面小圆的黑边，实现无缝融合！
		node.z_index = -i 
		
		add_child(node)
		hair_nodes.append(node)
		points.append(player.global_position)

func _physics_process(delta):
	if hair_nodes.size() == 0: return
	
	if "show_hair_and_ears" in player:
		visible = player.show_hair_and_ears
		if not visible: return

	# 1. 确定发根位置
	var current_offset = head_offset
	if sprite and sprite.flip_h: 
		current_offset.x = -current_offset.x
		
	points[0] = player.global_position + current_offset
	hair_nodes[0].global_position = points[0]

	# 2. 物理演算：后面的点追随前面的点
	for i in range(1, node_count):
		# target_pos 是前一个点的位置 (当前点要往它那里靠)
		var target_pos = points[i - 1]
		
		# 【解决没斜飘的核心】：
		# 必须把重力和风力**加在当前点(points[i])上**，然后再去追随目标！
		# 如果加在 target_pos 上，就会被上一个点强行拉回去，导致飘不起来。
		var current_gravity = gravity
		if sprite and sprite.flip_h: 
			current_gravity.x = -current_gravity.x # 转身时风向翻转
			
		# 让当前这节头发受到独立的环境力拉扯
		points[i] += current_gravity * delta
		
		# 【解决像糖葫芦的核心】：
		# 然后，使用相对较低的 follow_speed，让它平滑地往上一个点靠拢。
		# 这样节点之间就会被拉开一点距离，形成连续的流线型，而不是死死挤成一团。
		points[i] = points[i].lerp(target_pos, follow_speed * delta)
		
		# 将算好的坐标应用给 Sprite2D
		hair_nodes[i].global_position = points[i]
