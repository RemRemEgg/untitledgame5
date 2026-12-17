@tool
@icon("res://textures/editor/levelbody.svg")
class_name LevelCollider
extends CollisionShape3D

const MATERIAL_STPF := preload("res://shaders/world/solid_triplanar_fast.res")

@export var mesh: Mesh:
	set(v):
		mesh = v
		if mesh_inst: mesh_inst.mesh = mesh
@export var material: Material:
	set(v):
		material = v
		if mesh_inst: mesh_inst.material_override = material


@export var breakable: bool = false
@export var health: float = 2.0
@export var is_harmful: bool = false
@export var damage: float = 40.0


@export_tool_button("Update Mesh", "ToolTriangle") var auto_update_mesh_btn: Callable = auto_update_mesh
func auto_update_mesh() -> void:
	if shape:
		shape.changed.connect(update_mesh)
		update_mesh(true)

func update_mesh(override := false) -> void:
	if !shape: return
	
	if shape is BoxShape3D:
		if !(mesh is BoxMesh):
			if !override && mesh: return
			mesh = BoxMesh.new()
		(mesh as BoxMesh).size = (shape as BoxShape3D).size
		
	if shape is SphereShape3D:
		if !(mesh is SphereMesh):
			if !override && mesh: return
			mesh = SphereMesh.new()
		(mesh as SphereMesh).radius = (shape as SphereShape3D).radius
		(mesh as SphereMesh).height = (shape as SphereShape3D).radius*2.0
	
	if override: snap_to_grid()


@export_tool_button("Snap to Grid", "SnapGrid") var stg_btn: Callable = snap_to_grid
func snap_to_grid() -> void:
	var udrd := BuildTool.inst.get_undo_redo()
	udrd.create_action(&"Snap LevelCollider to grid")
	udrd.add_undo_property(self, &"position", position)
	
	var offset := Vector3.ZERO
	if mesh is BoxMesh:
		offset = (mesh as BoxMesh).size * 0.5
		offset -= offset.round()
	position = (position - offset).round() + offset
	
	udrd.add_do_property(self, &"position", position)
	udrd.commit_action()


@export_tool_button("Make Unique", "Unlinked") var unique_bts: Callable = make_unique
func make_unique() -> void:
	shape = shape.duplicate() as Shape3D
	mesh = mesh.duplicate() as Mesh
	auto_update_mesh()

@export_group("Mesh Inst (no touch)")
@export var mesh_inst: MeshInstance3D

func _init() -> void:
	pass


func _ready() -> void:
	if Engine.is_editor_hint():
		replace_with_packed.call_deferred()
		
	elif material == MATERIAL_STPF:
		material = material.duplicate() as Material
		(material as ShaderMaterial).set_shader_parameter(&"modulo", Color.from_hsv(randf(), randf_range(0.5, 1.0)**0.5, randf_range(0.5, 1.0)**0.5))
	
	mesh_inst.mesh = mesh
	mesh_inst.material_override = material

func replace_with_packed() -> void:
	var root := EditorInterface.get_edited_scene_root()
	var is_direct_node := scene_file_path.is_empty()
	if !is_direct_node || !owner: return
	
	var idx := get_index()
	var parent := get_parent()
	Util.remove_and_free(self)
	
	# not preload since it wont update when scene updates
	var scene := (load("res://rooms/level_collider.tscn") as PackedScene).instantiate() as LevelCollider
	scene.name = name
	parent.add_child(scene)
	parent.move_child(scene, idx)
	scene.owner = root
	
	scene.shape = BoxShape3D.new()
	scene.update_mesh(true)
	scene.auto_update_mesh()
	scene.snap_to_grid()
	scene.material = MATERIAL_STPF



func get_kicked(amount: float) -> void:
	if !breakable: return
	health -= amount
	if health > 0.0: return
	get_completely_destroyed()


func get_completely_destroyed(explodinated := true) -> void:
	var global_trans := global_transform
	Util.remove_and_free(self)
	if !explodinated: return
	var vfx_size := Vector3.ONE
	var vfx_amount := 10
	if mesh is BoxMesh:
		vfx_size = (mesh as BoxMesh).size
		vfx_amount += ceili((mesh as BoxMesh).size.dot(Vector3.ONE))
	VFXHandler.spawn_local(VFXHandler.BLOCK_BREAK, global_trans.origin, [global_trans.basis, vfx_size, vfx_amount])
