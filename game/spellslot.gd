class_name SpellSlot
extends RefCounted

var spider: PackedFloat64Array = [1.0, 1.0, 1.0]
var cards: Dictionary[Card, int]
var spells: Array[Spell]
var charges: float = 0.0
var hold_duration := 0.0
var input_target: StringName
var spell_id: int
var is_held: bool
var was_chained: bool

## Default 1.5
var cooldown := Stat.new(&"Cast CD", 1.5, 0.01, 9e9, false)
## Default 1
var max_charges := Stat.new(&"Cast Charges", 1.0, 1.0, 9e9)
## Default 1
var power := Stat.new(&"Cast Strength", 1.0, 0.01, 9e9)
## Default 1
var time := Stat.new(&"Cast Duration", 1.0, 0.01, 9e9)
## Default 1
var size := Stat.new(&"Cast Size", 1.0, 0.01, 9e9)
## All stats
var all_stats: Array[Stat] = [cooldown, max_charges, power, time, size]

func reset_stats() -> void:
	for stat in all_stats:
		stat.reset_value()
	
	spells.clear()


func calculate_stats() -> void:
	for stat in all_stats:
		stat.calculate_value()


func _init(id: int, input: StringName) -> void:
	spell_id = id
	input_target = input


func process(player: Player, delta: float) -> void:
	var is_use := Input.is_action_pressed(input_target)
	var is_just_use := Input.is_action_just_pressed(input_target)
	
	if is_use:
		if is_just_use && ( (player.last_magic == spell_id && player.magic_timer <= 0.75) || (player.magic_timer <= 0.0) ):
			was_chained = player.last_magic == spell_id && player.magic_timer > 0.0
			var casted := attempt_cast(player)
			if casted:
				player.last_magic = spell_id
				is_held = true
				hold_duration = 0.0
		if is_held:
			hold_duration += delta
			hold(player, delta)
	elif is_held:
		is_held = false
		stop(player)
	
	
	var cd := cooldown.value_with(player.magic_cd)
	if Util.crosses_int(cd, delta/cd):
		SFXHandler.play_world(SFXHandler.MAGIC_READY, player.global_position)
	charges = minf(charges + (delta/cd), max_charges.value_int)


func attempt_cast(player: Player) -> bool:
	if charges >= 1.0:
		charges -= 1.0
		player.magic_timer = 1.0
		cast(player)
		return true
	return false


func cast(player: Player) -> void:
	VFXHandler.spawn_remote(VFXHandler.PARTICLE_BURST, player.global_position, [3.0])
	VFXHandler.spawn_remote(VFXHandler.PARTICLE_GENERIC, player.global_position, [1.5])
	SFXHandler.play_world(SFXHandler.WAVE, player.global_position, 2.0, 0.08)
	
	var sed := Spell.SpellEventData.from_slot(self, player)
	
	for spell in spells:
		spell.cast(sed)


func hold(player: Player, delta: float) -> void:
	var sed := Spell.SpellEventData.from_slot(self, player, delta)
	
	for spell in spells:
		spell.hold(sed)


func stop(player: Player) -> void:
	var sed := Spell.SpellEventData.from_slot(self, player)
	
	for spell in spells:
		spell.stop(sed)


func recalc_spider_graph(player: Player) -> void:
	#var spells := Stat.new(&"spells", 1)
	#spells.adder += cast_hook.get_effect_count()
	Util.calculate_spider(spider, [
		[power, player.magic_power, time, player.magic_time], # strength
		[size, player.magic_size], # spells
		[max_charges, cooldown, player.magic_cd] # casting
	])
