extends Area2D
class_name Room

var limit_left: int
var limit_right: int
var limit_top: int
var limit_bottom: int

func _ready():
	collision_layer = 0
	collision_mask = 1 
	
	var shape_node = $CollisionShape2D
	var rect_shape = shape_node.shape as RectangleShape2D
	var extents = (rect_shape.size * shape_node.global_scale) / 2.0
	
	# 【关键修复】：必须使用 shape_node 的全局坐标，而不是房间根节点的全局坐标！
	var center = shape_node.global_position
	
	limit_left = int(center.x - extents.x)
	limit_right = int(center.x + extents.x)
	limit_top = int(center.y - extents.y)
	limit_bottom = int(center.y + extents.y)
	
	body_entered.connect(_on_body_entered)
	
	# 【新增】：游戏刚启动时，如果玩家直接出生在这个房间里，
	# 物理引擎可能不会触发 entered 信号，所以我们要手动检测一次。
	# 使用 call_deferred 确保物理树已经准备完毕
	call_deferred("_check_initial_overlap")

func _check_initial_overlap():
	var bodies = get_overlapping_bodies()
	for body in bodies:
		if body.has_method("change_room"):
			body.change_room(self)

func _on_body_entered(body):
	if body.has_method("change_room"):
		body.change_room(self)
