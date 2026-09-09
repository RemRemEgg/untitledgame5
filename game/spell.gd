class_name Spell
extends RefCounted

var multiplier: float = 1.0

var max_hold_duration: float = 0.0
var delta_buffer: float = 0.0
var dvfx: DynamicVFX


@warning_ignore("unused_parameter") func cast(sed: SpellEventData) -> void: pass
@warning_ignore("unused_parameter") func hold(sed: SpellEventData) -> void: pass
## NYI
@warning_ignore("unused_parameter") func stop(sed: SpellEventData) -> void: pass


## Wrapper method for Util.accumulate_delta
func tick_rate(sed: SpellEventData, rate: float = 1.0/8.0) -> bool:
	return Util.accumulate_delta([delta_buffer], sed.delta, rate)


class SpellEventData:
	var player: Player
	var delta: float
	var is_chain: bool
	var hold_duration: float
	var position: Vector3
	
	## Power multiplier for spells
	var power: float = 1.0
	## Time multiplier for spells
	var time: float = 1.0
	## Size multiplier for spells
	var size: float = 1.0
	
	static func from_slot(slot: SpellSlot, playr: Player, dlta: float = 0.0) -> SpellEventData:
		var sed := SpellEventData.new()
		sed.player = playr
		sed.delta = dlta
		sed.is_chain = slot.was_chained
		sed.hold_duration = slot.hold_duration
		sed.position = playr.position
		
		sed.power = slot.power.value_with(playr.magic_power)
		sed.time = slot.time.value_with(playr.magic_time)
		sed.size = slot.size.value_with(playr.magic_size)
		
		return sed
