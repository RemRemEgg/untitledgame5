## Dummy class to hold all spells as subclasses
class_name SpellsList
extends RefCounted



class DebugSpell extends Spell:
	func cast(sed: SpellEventData) -> void:
		sed.player.hud.add_chat_message(
			&"cast debug spell <p:%2.2f  t:%2.2f  s:%2.2f"
			% [sed.power, sed.time, sed.size], 2.0
		)
	
	func hold(sed: SpellEventData) -> void:
		sed.player.hud.add_chat_message(
			&"hold debug spell <p:%2.2f  t:%2.2f  s:%2.2f"
			% [sed.power, sed.time, sed.size], 2.0
		)
	
	func stop(sed: SpellEventData) -> void:
		sed.player.hud.add_chat_message(
			&"stop debug spell <p:%2.2f  t:%2.2f  s:%2.2f"
			% [sed.power, sed.time, sed.size], 2.0
		)


class WarpSpell extends Spell:
	var prqp := PhysicsRayQueryParameters3D.new()
	
	func _init() -> void:
		prqp.collision_mask = World.MASK_WORLD
	
	func cast(sed: SpellEventData) -> void:
		var dss: PhysicsDirectSpaceState3D = sed.player.get_world_3d().direct_space_state
		prqp.from = sed.player.camera.global_position
		prqp.to = prqp.from + sed.player.camera.global_basis.z * (-24 * sed.power * sed.size)
		sed.player.global_position = dss.intersect_ray(prqp).get(&"position", prqp.to)


class GravitySpell extends Spell:
	func cast(sed: SpellEventData) -> void:
		VFXHandler.spawn_remote_dynamic(DynamicVFX.PlayerFollowVFX.ID, [sed.player.uuid], VFXHandler.AREA_MINE, [sed.size*24.0, 9e9])
		dvfx = VFXHandler.get_latest_dynamic_vfx()
	
	func hold(sed: SpellEventData) -> void:
		pass
		#if !tick_rate(sed, 1 / 8.0): return
		#var radius := sed.size * 24.0
		##VFXHandler.spawn_remote(VFXHandler.SPELL_BLACK_HOLE, ed.position, [radius])
		#var players := Game.world.get_aoe_players(sed.position, radius, [sed.player])
		#for player in players:
			#if Game.world.has_line(sed.position, player.position):
				#var dir := sed.position-player.global_position
				#var length := dir.length()
				#dir *= (1.0-(length/radius)) * sed.power * 6.0 / (length)
				#player.take_knockback.rpc_id(player.uuid, dir)
	
	func stop(sed: SpellEventData) -> void:
		dvfx.despawn()
