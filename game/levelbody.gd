@tool
#@icon("res://textures/editor/levelbody.svg")
class_name LevelBody
extends RigidBody3D

enum Type {
	SOLID, ## Cannot be broken or moved through, solid to everything
	SCAFFOLD, ## Players and projectiles pass through it
	BREAKABLE ## Like solid, but takes damage from projectiles. Set health via [member health]
}

@export var bodytype: Type: set = update_bodytype

@export var material: Material
func propagate_material() -> void:
	if !material: set_default_material()
	for child: LevelCollider in find_children("*", "LevelCollider"):
		child.material = material
	for child: MeshInstance3D in find_children("*", "MeshInstance3D"):
		if child.get_parent() is not LevelCollider:
			child.material_override = material
@export_tool_button("Propagate Material", "MeshInstance3D") var prop_mat_btn := propagate_material

func update_bodytype(type: Type) -> void:
	bodytype = type
	set_default_material()
	match bodytype:
		Type.SOLID, Type.BREAKABLE:
			collision_layer = 0b0001_0001
			collision_mask = 0b0001_0001
		Type.SCAFFOLD:
			collision_layer = 0b0001_0000
			collision_mask = 0b0001_0000
	
func set_default_material() -> void:
	match bodytype:
		Type.SOLID: material = preload("res://shaders/world/solid_triplanar_fast.res")
		Type.SCAFFOLD: material = preload("res://shaders/world/scaffold.res")
		Type.BREAKABLE: material = preload("res://shaders/world/breakable.res")

func _init(type := Type.SOLID) -> void:
	bodytype = type

#@rpc("any_peer", "call_local", "reliable")
#func take_proj_hit(amount: float, dir: Vector3, pos: Vector3) -> void:
#	if bodytype == Type.BREAKABLE:
#		health -= amount
#		if health <= 0.0:
#			get_completely_destroyed_and_explodinated.rpc()
#			return
#	if !is_static:
#		apply_impulse(dir, pos)


#@rpc("authority", "call_local", "reliable")
#func get_completely_destroyed_and_explodinated() -> void:
#	var vfx_size := Vector3.ONE
#	var vfx_amount := 10
#	if mesh is BoxMesh:
#		vfx_size = (mesh as BoxMesh).size
#		vfx_amount += ceili((mesh as BoxMesh).size.dot(Vector3.ONE))
#	VFXHandler.spawn_local(VFXHandler.BLOCK_BREAK, global_position, [global_basis, vfx_size, vfx_amount])
#	get_parent().remove_child(self)
#	queue_free()


@rpc("any_peer", "call_local", "unreliable")
@warning_ignore("native_method_override")
func apply_central_impulse(impulse: Vector3) -> void:
	super(impulse)


func _process(_delta: float) -> void: pass
func _physics_process(_delta: float) -> void: pass
