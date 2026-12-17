class_name Player
extends Entity

func get_seralized_projectiles() -> Array[Dictionary]:
	return [procgun.pproj.seralize()]
func set_seralized_projectiles(info: Dictionary) -> void:
	pproj = ProcProj.deseralize(info)

var uuid: int = 0

var camera: Camera3D
var player_model: PlayerModel
const NODEPTH_ALPHA: float = 0.25
@onready var collider: CollisionShape3D = $collider
@onready var hud: HUD
@onready var cards_menu: CardsMenu = get_node_or_null(^"camera/ui3d_container/ui3d_vp/cards_menu")
@onready var proj_spawner: MultiplayerSpawner = $proj_spawner
var nametag: Label3D
var nametag_color: Color
@onready var healthbar: Sprite3D = $nametag/healthbar
@onready var armorbar: Sprite3D = $nametag/armorbar
@onready var health_gradient := (healthbar.texture as GradientTexture2D).gradient
@onready var armor_gradient := (armorbar.texture as GradientTexture2D).gradient

var spider: PackedFloat64Array = [0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5]
var is_spectator: bool = false
var is_immortal: bool = true
var stasis: Vector3 = Vector3.ZERO
var time_survived: float = 0.0
var kills: int = 0
var deaths: int = 0
var last_damage_uuid: int
var last_damage_stamp: float

var slide_shape: CapsuleShape3D
var slide_psqp: PhysicsShapeQueryParameters3D
var slide_vfx_timer: float = 0.0
var melee_shape: SphereShape3D
var melee_psqp: PhysicsShapeQueryParameters3D
var melee_timer: float = -1.0
var melee_exclude: Array[RID]
var rest_result: PhysicsGetRestInfoResult3D

func set_data(data: Network.PlayerInfo) -> void:
	camera = $camera as Camera3D
	camera.current = true
	player_model = $player_model as PlayerModel

	var mat := player_model.material as StandardMaterial3D
	nametag_color = set_material_colors(mat, data.color)
	
	nametag = $nametag as Label3D
	nametag.visible = false
	hud = $camera/hud as HUD
	uuid = data.uuid

func set_material_colors(mat: StandardMaterial3D, color: Color) -> Color:
	mat.albedo_color = color
	mat.emission = color
	(mat.next_pass as StandardMaterial3D).albedo_color = color * 0.5
	(mat.next_pass as StandardMaterial3D).albedo_color.a = 0.08
	var col := (color + Color.WHITE*0.25) / 1.25
	(mat.next_pass.next_pass as ShaderMaterial).set_shader_parameter(&"color", Vector3(col.r, col.g, col.b))
	return col

var cards: Dictionary[Card, int]
var deck_weights: Dictionary[CardDeck, float]
var rarity_weights: PackedFloat64Array
var card_draw_mod: int
var stamina: float = 0.0
var armor: float = 0.0
var magic_timer: float = 0.0
var is_holding_spell: bool = false
var last_magic: int = 0
var armor_regen_delay: float = 0.0
var is_floor: bool = 0
var is_use: bool = false
var is_use_alt: bool = false
var is_firing: bool = false
var dash_type: int = 5
var jump_buffer: float = -1
var wall_buffer: float = 0.0
var wall_normal: Vector3
var jumps: int = 0
var bounds_ignore: float = 0.0
var can_shoot: bool = false
var procgun: ProcGun
var pproj: ProcProj
var gun: Gun

# max_health speed accel
## Default false
var full_auto := false
## Default 10.0
var jump := Stat.new(&"Jump Height", 10.0, 0.5)
## Default 2
var max_jumps := Stat.new(&"Jumps", 2, 1)
## Default 1
var max_stamina := Stat.new(&"Stamina", 1.0, 0.0)
## Default 24.0
var armor_density := Stat.new(&"Armor Strength", 30.0, 0.0)
## Default 6.0
var armor_regen := Stat.new(&"Armor Regen", 6.0, 0.0)
## Default 0.4
var melee_cd := Stat.new(&"Melee CD", 0.4, 0.01, 9e9, false)
## Default 20.0
var melee_damage := Stat.new(&"Melee Damage", 20.0)
## Default 1.0
var magic_cd := Stat.new(&"All Spell CD", 1.0, 0.01, 9e9, false)
## Adder & Multiplier. Default 0 & 1
var magic_power := Stat.new(&"All Cast Strength", 0.0, 0.01, 9e9)
## Adder & Multiplier. Default 0 & 1
var magic_time := Stat.new(&"All Cast Duration", 0.0, 0.01, 9e9)
## Adder & Multiplier. Default 0 & 1
var magic_size := Stat.new(&"All Cast Size", 0.0, 0.01, 9e9)
## All stats
var all_stats: Array[Stat] = [max_health, armor_density, armor_regen, speed, accel, jump, max_jumps, max_stamina, melee_cd, melee_damage, magic_cd, magic_power, magic_time, magic_size]

## Hook for player shooting their gun
## [codeblock]func(n:int, p:Player) -> void:[/codeblock]
var shooting_hook := EventHook.new()
## Hook for player taking damage. Player is [code]de.target_entity[/code].
## [codeblock]func(n:int, de:DamageEvent) -> void:[/codeblock]
var damage_hook := EventHook.new()
## Hook for player meleeing objects
var melee_hook := EventHook.new()
## Hook for player casting any spells. Called once per spell cast, not once per effect
var spell_hook := EventHook.new()
## Hook for player armor breaking
var armor_break_hook := EventHook.new()
## All hooks
var all_hooks: Array[EventHook] = [shooting_hook, damage_hook, melee_hook, spell_hook, armor_break_hook]

## First spell
## [codeblock]func(n:int, p:Player) -> void:[/codeblock]
var spell_1 := Spell.new()
## Second spell
## [codeblock]func(n:int, p:Player) -> void:[/codeblock]
var spell_2 := Spell.new()

func reset_stats() -> void:
	for deck in Card.DECKS:
		deck_weights[deck] = 1.0
	rarity_weights = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
	card_draw_mod = 0

	full_auto = false
	for stat in all_stats:
		stat.reset_value()

	for hook in all_hooks:
		hook.clear_effects()

	procgun.reset_stats()
	spell_1.reset_stats()
	spell_2.reset_stats()


func calculate_stats() -> void:
	for stat in all_stats:
		stat.calculate_value()

	procgun.calculate_stats()
	spell_1.calculate_stats()
	spell_2.calculate_stats()


func _ready() -> void:
	procgun = ProcGun.new()
	gun = Gun.new()
	pproj = ProcProj.new()
	procgun.pproj = pproj
	reset_stats()
	calculate_stats()

	melee_shape = SphereShape3D.new()
	melee_psqp = PhysicsShapeQueryParameters3D.new()
	melee_psqp.exclude = melee_exclude
	melee_psqp.shape = melee_shape

	slide_shape = CapsuleShape3D.new()
	slide_shape.radius = 1.3
	slide_shape.height = 4.2
	slide_psqp = PhysicsShapeQueryParameters3D.new()
	slide_psqp.exclude = [get_rid()]
	slide_psqp.shape = slide_shape
	slide_psqp.collision_mask = World.MASK_ALL
	rest_result = PhysicsGetRestInfoResult3D.new()

	Network.add_proj_spawner(proj_spawner, true)


func _physics_process(delta: float) -> void:
	for stat in all_stats:
		stat.update(delta)

	# inputs & fov
	is_floor = is_on_floor()
	is_use = Input.is_action_pressed(&"use")
	is_use_alt = Input.is_action_pressed(&"use_alt")
	camera.fov = move_toward(camera.fov, (55.0) if (is_use_alt) else (115.0), delta*800.0)

	# during world loading
	if stasis:
		velocity = Vector3.ZERO
		global_position = stasis
		update_animation_data(delta)
		return
	# during game, while dead
	if is_spectator:
		return spectator_process(delta)

	# sliding
	if Input.is_action_pressed(&"slide"):
		slide_vfx_timer -= delta
		var dss := get_world_3d().direct_space_state
		slide_psqp.transform = global_transform.translated(Vector3(0.0, -0.15, 0.0))
		slide_psqp.exclude = [get_rid()]

		for i in 2:
			if dss.get_rest_info_into(slide_psqp, rest_result):
				var normal := rest_result.normal
				var colc := instance_from_id(rest_result.collider_id) as PhysicsBody3D
				slide_psqp.exclude = [get_rid(), colc.get_rid()]

				var dot := minf(velocity.dot(normal), 0.0)
				if normal.dot(Vector3.UP) >= 0.5 && dot < 0.0: is_floor = true

				velocity -= dot * normal
				if slide_vfx_timer <= 0.0:
					VFXHandler.spawn(VFXHandler.PLAYER_SLIDE, rest_result.point + normal*0.1, [uuid, velocity])
					slide_vfx_timer = 0.0
				velocity += normal * delta * 32.0
			else: break
		if slide_vfx_timer == 0.0: slide_vfx_timer = 0.5

	stamina = minf(stamina + delta * (2.0 if is_floor else 0.8), max_stamina.value) # dash recharge
	if armor_regen_delay <= 0.0: armor = minf(armor + delta*armor_regen.value, armor_density.value)
	time_survived += delta
	magic_timer -= delta
	armor_regen_delay -= delta
	bounds_ignore -= delta
	melee_timer -= delta
	if is_floor: jumps = max_jumps.value_int

	# jumps
	var g_mult := 1.0
	jump_buffer -= delta
	wall_buffer -= delta
	if Input.is_action_just_pressed(&"jump"):
		jump_buffer = 0.2
	if is_on_wall():
		wall_buffer = 0.1
		wall_normal = get_wall_normal()
		if velocity.y <= 0.0: g_mult *= 0.25
	if jump_buffer >= 0.0:
		# wall jump
		if wall_buffer >= 0.0:
			velocity += wall_normal * jump.value * 0.8
			velocity.y = jump.value
			jumps = max_jumps.value_int
			jump_buffer = -1.0
			VFXHandler.spawn(VFXHandler.PLAYER_DUST, global_position-Vector3(0.0, 1.3, 0.0), [uuid])
			SFXHandler.play_world(SFXHandler.JUMP, global_position-Vector3(0.0, 1.3, 0.0), 0.0)
		# normal jump
		elif jumps > 0:
			# jump higher based on horizontal velocity. ground jumps only
			var boost := Vector2(velocity.x, velocity.z).length()
			boost = boost / (boost + 32.0)
			if !is_floor: boost = 0.0
			velocity.y = maxf(velocity.y, 0.0) + jump.value*(1.0+boost)
			jumps -= 1
			jump_buffer = -1.0
			VFXHandler.spawn(VFXHandler.PLAYER_DUST, global_position-Vector3(0.0, 1.3, 0.0), [uuid])
			SFXHandler.play_world(SFXHandler.JUMP, global_position-Vector3(0.0, 1.3, 0.0), 0.0)

	# high jump & gravity
	if velocity.y > 0.0 && Input.is_action_pressed(&"jump"):
		g_mult *= 0.65
	velocity += Vector3(0.0, -32.0, 0.0) * delta * g_mult

	# handle movement
	var input_dir := Input.get_vector(&"left", &"right", &"forward", &"backward")
	if is_floor || input_dir:
		var dir_3 := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
		var intent := Vector2(dir_3.x, dir_3.z) # flattened & transformed input direction
		movement_update_flat(self, intent, delta)

	# physics processing
	var pvel := velocity
	move_and_slide()

	# collisions
	for col_idx in get_slide_collision_count():
		var col := get_slide_collision(col_idx)
		
		var shape := col.get_collider_shape()
		if shape is LevelCollider:
			var lc := shape as LevelCollider
			if lc.is_harmful && bounds_ignore <= 0.0:
				take_damage(DamageEvent.new(maxf(max_health.value * 0.2, health * 0.5), col.get_normal() * 24.0, DamageEvent.TYPE_BORDER))
				bounds_ignore = 0.1
		
		
		# push objects
		var colc := col.get_collider()
		if colc is LevelBody:
			var impact := -col.get_normal() * pvel.length()
			(colc as LevelBody).apply_central_impulse.rpc(impact * 0.5)

		# push players
		if colc is Player:
			var impact := -col.get_normal() * pvel.length()
			(colc as Player).take_damage_seralized.rpc(DamageEvent.new(0.0, impact * 0.45, DamageEvent.TYPE_MELEE).seralize())

	# melee
	if melee_timer >= 0.0:
		melee(pvel)


	# fire gun
	var b_trans := camera.global_transform
	b_trans.origin += Vector3(0.0, -0.1, 0.0)
	is_firing = (is_use) if full_auto else (Input.is_action_just_pressed(&"use"))
	var update_gun: bool = is_firing && can_shoot && !Input.is_action_pressed(&"view_info") && !Console.visible
	procgun.process(gun, b_trans, self, delta, update_gun)

	update_spells(delta)
	update_animation_data(delta)


func spectator_process(delta: float) -> void:
	var input_dir := Input.get_vector(&"left", &"right", &"forward", &"backward")
	var h_dir := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var v_dir := Input.get_axis(&"slide", &"jump")
	velocity += Vector3(h_dir.x, v_dir, h_dir.z) * delta * 256.0
	velocity /= 512.0 ** (delta * 2.0)
	global_position += velocity * delta * (3.0 if Input.is_action_pressed(&"dash") else 1.5)


func update_spells(delta: float) -> void:
	var is_use_s1 := Input.is_action_pressed(&"magic_1")
	var is_use_s2 := Input.is_action_pressed(&"magic_2")

	if !is_use_s1: spell_1.process(self, delta)
	if !is_use_s2: spell_2.process(self, delta)

	if is_use_s1:
		if Input.is_action_just_pressed(&"magic_1") && ( (last_magic == 0 && magic_timer <= 0.75) || (magic_timer <= 0.0) ):
			var cast_success := spell_1.attempt_cast(self, last_magic == 0 && magic_timer > 0.0)
			if cast_success:
				last_magic = 0
				is_holding_spell = true
		if is_holding_spell:
			spell_1.hold(self, delta)

	elif is_use_s2:
		if Input.is_action_just_pressed(&"magic_2") && ( (last_magic == 1 && magic_timer <= 0.75) || (magic_timer <= 0.0) ):
			var cast_success := spell_2.attempt_cast(self, last_magic == 1 && magic_timer > 0.0)
			if cast_success:
				last_magic = 1
				is_holding_spell = true
		if is_holding_spell:
			spell_2.hold(self, delta)

	else:
		if is_holding_spell:
			if last_magic == 0:
				spell_1.release(self)
			else:
				spell_2.release(self)
		
		is_holding_spell = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var iemm := event as InputEventMouseMotion
		var sens := 0.48 if is_use_alt else 1.0
		var delta_y := deg_to_rad(-iemm.relative.x * 0.2 * sens)
		rotate_y(delta_y)
		camera.rotation.x = clampf(deg_to_rad(-iemm.relative.y * 0.2 * sens) + camera.rotation.x, -PI/2, PI/2)
		return
	if !is_spectator && !stasis:
		if event.is_action_pressed(&"dash") && stamina >= 1.0:
			dash()
			stamina -= 1.0
		if event.is_action_pressed(&"reload") && gun.reload == 0:
			gun.reload = procgun.reload_time.value
		if event.is_action_pressed(&"melee") && melee_timer <= -melee_cd.value:
			melee_timer = 0.333
			melee_exclude = [get_rid()]
			animation_data[ANIM_MELEE] = 0.0


func _unhandled_key_input(event: InputEvent) -> void:
		var iek := event as InputEventKey
		if !Input.is_action_pressed(&"dbg_button"): return
		match iek.keycode:
			KEY_J when iek.pressed:
				var pp := camera.compositor.compositor_effects[0] as PanniniProjection
				pp.enabled = !pp.enabled
			KEY_K when iek.pressed:
				var de := DamageEvent.new(float(0xd1edeadd1e)**3, Vector3.ZERO, DamageEvent.TYPE_KILLBIND)
				if hud.info_holder.visible && !hud.info.player_name.text.is_empty():
					for pi:Network.PlayerInfo in Network.players.values():
						if pi.name == hud.info.player_name.text:
							Console.print(&"killbinded '%s'" % pi.name)
							de.source_entity = self
							pi.linked_player.take_damage_seralized.rpc(de.seralize())
				else:
					Console.print(&"killbinded")
					take_damage(de)
			KEY_P when iek.pressed:
				if is_spectator: exit_spectator.rpc()
				else: enter_spectator.rpc()
			KEY_O:
				gun.clip = procgun.clip_size.value_int
				gun.reload = 0.0
				gun.fire_timer = 1.0
				can_shoot = true
			KEY_N:
				health = max_health.value
				armor = armor_density.value
			KEY_I when iek.pressed:
				is_immortal = !is_immortal
			KEY_T when iek.pressed:
				update_cards()
			KEY_M when iek.pressed:
				for i in 10: add_card(Card.ALL_CARDS.pick_random() as Card)
			KEY_J when iek.pressed:
				full_auto = !full_auto
			KEY_X when iek.pressed:
				var trans := camera.global_transform
				var radius := 8.0
				trans.origin = global_position + camera.global_basis.z * -(radius + 4.0)
				FieldHandler.spawn(FieldHandler.ELECTRICITY, trans, radius, 10.0, 10.0)
				#FieldHandler.spawn(FieldHandler.MINE, trans, radius, 10.0, 1.0)
				#FieldHandler.spawn(FieldHandler., trans, radius, 10.0, 1.0)
				#DebugMarker.mark_location(global_position + camera.global_basis.z*-4, Color.DARK_RED, 3.0/60.0, 1.0)
			KEY_E when iek.pressed:
				var mine := Mine.create(global_position + camera.global_basis.z*-2, 8.0, 10.0)
				mine.linear_velocity = camera.global_basis.z*-16
				#mine.create_tween().tween_property(mine, ^"position", camera.global_basis.z*-10, 1.0).as_relative().set_trans(Tween.TRANS_CUBIC)
			KEY_D when iek.pressed:
				var de := DamageEvent.new(10.0)
				take_damage(de)
				hud.add_chat_message("health: %5.1f armor: %5.1f" % [health, armor])


func dash() -> void:
	SFXHandler.play_world(SFXHandler.DASH, global_position)
	match dash_type:
		0: velocity += (camera.global_transform.basis.z) * speed.value * -1.0
		1: velocity = (camera.global_transform.basis.z) * speed.value * -1.2
		2: velocity = (camera.global_transform.basis.z) * -velocity.length()
		3: velocity = (camera.global_transform.basis.z) * speed.value * -(1.5 + camera.global_transform.basis.z.dot(-velocity.normalized())*0.75)
		4:
			var dir := Input.get_vector(&"left", &"right", &"forward", &"backward")
			var dir_3 := (camera.global_transform.basis * Vector3(dir.x, 0, dir.y)).normalized()
			if !dir: dir_3 = -camera.global_transform.basis.z
			dir_3 *= speed.value * 1.2
			velocity = Vector3(dir_3.x, velocity.y*0.5+dir_3.y, dir_3.z)
		5: # this is the one used
			var dir := Input.get_vector(&"left", &"right", &"forward", &"backward")
			if !dir: dir = Vector2(0, -1)
			var target := (camera.global_transform.basis * Vector3(dir.x, 0, dir.y)).normalized()
			var bonus := maxf(0.1, velocity.normalized().dot(target) * 0.9)
			velocity = velocity*bonus + Vector3(target.x, target.y, target.z)*get_dash_power()*0.85


func get_dash_power() -> float:
	return minf(speed.value, accel.value/3.0)


func melee(vel: Vector3) -> void:
	var dss: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var pos := global_position + (camera.global_basis * Vector3(0.0, 0.0, -1.3))
	melee_psqp.transform.origin = pos
	melee_psqp.exclude = melee_exclude

	# hit players
	melee_psqp.collision_mask = 0b0010_0010
	var bonus := velocity.length_squared()
	bonus = bonus / (bonus + (64.0**2))
	melee_shape.radius = 1.2 + bonus*1.2
	if dss.get_rest_info_into(melee_psqp, rest_result):
		var colc := instance_from_id(rest_result.collider_id) as PhysicsBody3D
		melee_exclude.append(colc.get_rid())
		if colc is Player:
			var pl := colc as Player
			var dir := global_position.direction_to(pl.global_position) * 12.0
			var de := DamageEvent.new(melee_damage.value, dir + vel*1.2, DamageEvent.TYPE_MELEE)
			de.source_entity = self
			pl.take_damage_seralized.rpc(de.seralize())
			hud.hit_marker_timer = 0.15
			SFXHandler.play_world_local(SFXHandler.HIT, pl.global_position, -0.15, 1.0, true)

		var norm := rest_result.normal.slerp(camera.global_basis.z, 0.5)
		_melee_hit(vel, rest_result.point, norm, colc)
		return

	# hit objects
	melee_psqp.collision_mask = 0b0001_0001
	melee_shape.radius = 1.0
	while _melee_test_objects(dss, vel):
		melee_psqp.exclude = melee_exclude
		vel = velocity


func _melee_test_objects(dss: PhysicsDirectSpaceState3D, vel: Vector3) -> bool:
	if dss.get_rest_info_into(melee_psqp, rest_result):
		var colc := instance_from_id(rest_result.collider_id) as PhysicsBody3D
		melee_exclude.append(colc.get_rid())
		
		if colc is RigidBody3D:
			var dir := global_position.direction_to(colc.global_position) * melee_damage.value * 4.0
			(colc as RigidBody3D).apply_central_impulse(dir + vel*1.2)
		
		
		var sownr := colc.shape_owner_get_owner(colc.shape_find_owner(rest_result.collider_shape))
		if sownr is LevelCollider:
			var lvlc := sownr as LevelCollider
			lvlc.get_kicked(melee_damage.value)
		
		
		
		#if colc is LevelBody:
		#	var dir := global_position.direction_to(colc.global_position) * 16.0
		#	var ipos := rest_result.point - colc.global_position
		#	var dmg := melee_damage.value * (1.0 + Util.hp(velocity.length_squared(), 32.0**2))
		#	(colc as LevelBody).take_proj_hit.rpc_id(1, dmg, dir, ipos)
		#	# kick through breakable levelbodies
		#	if (colc as LevelBody).bodytype == LevelBody.Type.BREAKABLE && (colc as LevelBody).health-dmg <= 0.0:
		#		_melee_hit(vel, rest_result.point, Vector3.ZERO, colc)
		#		melee_timer = minf(0.3333, melee_timer + 0.1111)
		#		animation_data[ANIM_MELEE] = 1.0 - (melee_timer * 3.0)
		#		return true
#
		#elif colc is RigidBody3D:
		#	var dir := global_position.direction_to(colc.global_position) * melee_damage.value * 4.0
		#	(colc as RigidBody3D).apply_central_impulse.rpc(dir + vel*1.2)
		
		

		var norm := rest_result.normal.slerp(camera.global_basis.z, 0.5)
		_melee_hit(vel, rest_result.point, norm, colc)
		return true
	return false



func _melee_hit(vel: Vector3, pos: Vector3, normal: Vector3, pb3d: PhysicsBody3D) -> void:
	if normal && vel.dot(normal) < 0.0:
		velocity = vel.bounce(normal)
		if velocity:
			velocity *= 1.0 + maxf(velocity.normalized().dot(normal)*0.1, 0.0)
	jumps = max_jumps.value_int

	var ed := EventHook.EventData.from_player(self)
	ed.position = pos
	ed.normal = normal
	ed.hit_pb3d = pb3d
	melee_hook.execute(ed)

	VFXHandler.spawn(VFXHandler.PLAYER_DUST, pos, [uuid, 4.0])
	SFXHandler.play_world(SFXHandler.KICK, pos, -15)


func game_start() -> void:
	stasis = Vector3.ZERO
	time_survived = 0.0
	can_shoot = true
	update_cards()
	await get_tree().create_timer(1.0).timeout
	is_immortal = false
	if (!Network.is_server && Console.CLIENT_DUMMY):
		enter_spectator()


@rpc("any_peer", "call_local", "reliable")
func take_damage_seralized(data: Array[Variant]) -> void:
	if !is_multiplayer_authority(): return
	var de := DamageEvent.deseralize(data)
	take_damage(de)

func take_damage(de: DamageEvent) -> void:
	de.target_entity = self

	var ed := EventHook.EventData.from_player(self)
	ed.damage = de
	damage_hook.execute(ed)

	take_knockback(de.knockback)

	if is_immortal: return
	if de.source_entity:
		last_damage_uuid = de.source_uuid
		last_damage_stamp = time_survived
	
	var damage_taken := 0.0
	var armor_damage := minf(de.amount, armor)
	var overflow := de.amount - armor_damage
	
	var avg_dr := ( lerpf(0.5, 0.0, armor / armor_density.value) +
					lerpf(0.5, 0.0, (armor - armor_damage) / armor_density.value) ) / 2.0
	damage_taken = (armor_damage * avg_dr) + overflow

	# armor break & damage
	var armor_broke := armor > 0.0 && armor-armor_damage <= 0.0
	armor = maxf(armor - armor_damage, 0.0)
	if armor_broke:
		ed = EventHook.EventData.from_player(self)
		ed.damage = de
		armor_break_hook.execute(ed)

	health -= damage_taken
	armor_regen_delay = 3.0

	VFXHandler.spawn(VFXHandler.PLAYER_DUST, global_position, [uuid])
	SFXHandler.play_user(SFXHandler.HURT, -10.0 if de.is_dot else -0.5)
	hud.hurt_timer = 0.35
	if health <= 0.0 && !is_immortal:
		if !de.source_uuid && (time_survived - last_damage_stamp) <= 4.0:
			de.source_uuid = last_damage_uuid
			de.source_entity = Network.player_from_uuid(de.source_uuid)
		Network.death_message.rpc(de.seralize())

		if de.source_entity && de.source_entity is Player:
			(de.source_entity as Player)._on_player_kill.rpc()

		Console.print(&"im so dead :c bleh")
		death()


@rpc("any_peer", "call_local", "reliable")
func take_knockback(knockback: Vector3) -> void:
	velocity += knockback


func on_round_end(won: bool) -> void:
	respawn()
	if won:
		hud.win_lose_timer = 3.0
		hud.is_win = true
		SFXHandler.play_user(SFXHandler.POWERUP, 0.0)
	else:
		SFXHandler.play_user(SFXHandler.LOSE, 0.0)


func death() -> void:
	sync_kd.rpc(kills, deaths + 1)
	VFXHandler.spawn(VFXHandler.PLAYER_DEATH, global_position, [uuid])
	SFXHandler.play_world(SFXHandler.DEATH, global_position, 1.0)
	can_shoot = false
	is_immortal = true
	enter_spectator.rpc()
	Network.player_died.rpc_id(1, time_survived)
	hud.win_lose_timer = 3.1
	hud.is_win = false


func respawn() -> void:
	can_shoot = false
	is_immortal = true
	health = max_health.value
	armor = armor_density.value
	exit_spectator.rpc()
	scale = Vector3.ONE


@rpc("authority", "call_local", "reliable")
func enter_spectator() -> void:
	is_spectator = true
	player_model.visible = false
	nametag.modulate = Color.WEB_GRAY
	nametag.scale = Vector3.ONE * 0.5
	healthbar.visible = false
	armorbar.visible = false
	collider.disabled = true
@rpc("authority", "call_local", "reliable")
func exit_spectator() -> void:
	is_spectator = false
	player_model.visible = true
	nametag.modulate = nametag_color
	nametag.scale = Vector3.ONE
	healthbar.visible = true
	armorbar.visible = true
	collider.disabled = false
	velocity = Vector3.ZERO


@rpc("any_peer", "call_local", "reliable")
func _on_player_kill() -> void:
	sync_kd.rpc(kills + 1, deaths)
	health += 0.6 * (max_health.value - health)
	armor += 0.6 * (armor_density.value - armor)
	armor_regen_delay = 0.0
@rpc("authority", "call_local", "reliable")
func sync_kd(k: int, d: int) -> void:
	kills = k
	deaths = d


#region cards

func _card_adder(deck: Dictionary[Card, int], card: Card, count: int = 1, netsync: bool = true) -> void:
	count = deck.get(card, 0) + count
	deck[card] = count
	if netsync: Network.update_card_picked.rpc(card.uuid, count)
	if count <= 0: deck.erase(card)


func add_card(card: Card, count: int = 1) -> void:
	_card_adder(cards, card, count)


func add_spell_card(card: Card, spell: Spell, count: int = 1) -> void:
	_card_adder(cards, card, count)
	_card_adder(spell.cards, card, count, false)


func update_cards() -> void:
	reset_stats()
	var cd := Card.CardData.from_player(self)

	for card in cards: # for each card
		if card.use_spell_selection: continue
		cd.n = cards[card]
		card.card_effect.call(cd)

	cd.selected_spell = spell_1
	for card in spell_1.cards: # for each card spell 1
		if !card.use_spell_selection: continue
		cd.n = spell_1.cards[card]
		card.card_effect.call(cd)

	cd.selected_spell = spell_2
	for card in spell_2.cards: # for each card spell 2
		if !card.use_spell_selection: continue
		cd.n = spell_2.cards[card]
		card.card_effect.call(cd)

	calculate_stats()
	update_spider_graphs()
	gun.clip = procgun.clip_size.value_int
	gun.reload = 0.0
	health = max_health.value
	armor = armor_density.value

#endregion

#region animations

enum {ANIM_STATE, ANIM_VELOCITY, ANIM_DIRECTION, ANIM_MELEE, ANIM_MAGIC, ANIM_RELOAD, ANIM_HEALTH, ANIM_HURT, ANIM_ARMOR}
var animation_data: Array[float] = [0.0, 0.0, 0.0, 2.0, 0.0, 0, 0.0, 0.5, 1.0, 0.0]

func update_animation_data(delta: float) -> void:
	animation_data[ANIM_STATE] = (is_floor)

	animation_data[ANIM_VELOCITY] = velocity.length_squared()
	animation_data[ANIM_DIRECTION] = Vector2(velocity.x, velocity.z).angle()
	animation_data[ANIM_MELEE] += delta * 3.0
	animation_data[ANIM_MAGIC] = maxf(magic_timer, 0.0) + float(is_holding_spell)
	animation_data[ANIM_RELOAD] = (gun.reload*PI*2.0/procgun.reload_time.value) if (gun.reload) else (1.0-gun.fire_timer)**3.0*2.0
	animation_data[ANIM_HEALTH] = health / max_health.value
	animation_data[ANIM_HURT] = move_toward(animation_data[ANIM_HURT], health / max_health.value, delta*2.0)
	animation_data[ANIM_HURT] = max(animation_data[ANIM_HURT], animation_data[ANIM_HEALTH])
	animation_data[ANIM_ARMOR] = armor / armor_density.value


func update_spider_graphs() -> void:
	recalc_spider_graph()
	procgun.recalc_spider_graph()
	spell_1.recalc_spider_graph(self)
	spell_2.recalc_spider_graph(self)
	spider = [
		spider[0],
		spider[1],
		spider[2],
		procgun.spider[0],
		procgun.spider[1],
		procgun.spider[2],
		spell_1.spider[0],
		spell_1.spider[1],
		spell_1.spider[2],
		spell_2.spider[0],
		spell_2.spider[1],
		spell_2.spider[2],
	] as PackedFloat64Array
	_sync_spider_graph.rpc(spider)


func recalc_spider_graph() -> void:
	var melee_hk := Stat.new(&"melee_hk", 1)
	melee_hk.adder += melee_hook.get_effect_count()
	Util.calculate_spider(spider, [
		[melee_hk, melee_cd, melee_damage], # melee
		[speed, accel, jump, max_jumps, max_stamina], # agility
		[max_health, armor_density, armor_regen] # defense
	])


@rpc("authority", "call_remote", "reliable")
func _sync_spider_graph(data: PackedFloat64Array) -> void:
	spider = data


#endregion
