@abstract
class_name DynamicVFX
extends Node3D

enum {
	PLAYER_FOLLOW,
	PLAYER_FACING,
}

var owner_uuid: int
var powner: Player


@abstract
func _setup(data: Array[Variant], sub_vfx_id: int, sub_vfx_data: Array[Variant]) -> void;
@abstract
func _despawn() -> void;

func despawn() -> void: _despawn_sync.rpc()
@rpc("any_peer", "call_local", "reliable")
func _despawn_sync() -> void:
	_despawn()
	Util.remove_and_free(self)


func set_player(id: int) -> void:
	owner_uuid = id
	powner = Network.player_from_uuid(id)


func require_data_size(data: Array[Variant], at_least: int) -> bool:
	if data.size() < at_least:
		queue_free()
		Console.print_err(&"Failed to make VFX, not enough data provided. Got %s, expected %s" % [data.size(), at_least])
		return false
	return true


## Data: [player_uuid]
class PlayerFollowVFX extends DynamicVFX:
	const ID := PLAYER_FOLLOW
	
	var linked_vfx: Node3D
	
	func _setup(data: Array[Variant], sub_vfx_id: int, sub_vfx_data: Array[Variant]) -> void:
		if !require_data_size(data, 1): return
		set_player(data[0])
		linked_vfx = VFXHandler.spawn_local(sub_vfx_id, Vector3(), sub_vfx_data)
	
	func _process(_delta: float) -> void:
		linked_vfx.global_position = powner.global_position
	
	func _despawn() -> void:
		Util.remove_and_free(linked_vfx)


## Data: [player_uuid, distance]
class PlayerFacingVFX extends DynamicVFX:
	const ID := PLAYER_FACING
	
	var distance: float
	var linked_vfx: Node3D
	
	func _setup(data: Array[Variant], sub_vfx_id: int, sub_vfx_data: Array[Variant]) -> void:
		if !require_data_size(data, 2): return
		set_player(data[0])
		distance = data[1]
		
		linked_vfx = VFXHandler.spawn_local(sub_vfx_id, Vector3(), sub_vfx_data)
	
	func _process(_delta: float) -> void:
		linked_vfx.global_position = powner.camera.global_transform.translated_local(Vector3(0, 0, -distance)).origin
	
	
	func _despawn() -> void:
		Util.remove_and_free(linked_vfx)
