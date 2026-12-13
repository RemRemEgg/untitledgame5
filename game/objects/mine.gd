@warning_ignore("missing_tool")
class_name Mine extends LevelBody

const PACKED = preload("uid://y5vasgecxtxh")

static func create(pos: Vector3, radius: float, duration: float, damage_ := 64.0, knockback_ := 3.0) -> Mine:
	var mine := PACKED.instantiate() as Mine
	Game.world.projectiles.add_child(mine)
	mine.position = pos
	mine.set_radius(radius)
	mine.time_left = duration
	mine.damage = damage_
	mine.knockback = knockback_
	return mine

@export var center_mesh: MeshInstance3D
@export var radius_mesh: MeshInstance3D

var damage := 0.0
var knockback := 0.0
var time_left := 10.0
var startup_timer := 0.0
const TRIGGER_DELAY := 0.25
const STARTUP_DELAY := 0.25
const EXPAND_DELAY := 0.6

func _ready() -> void:
	radius_mesh.scale *= 0.08
	center_mesh.scale *= 0.7
	center_mesh.set_instance_shader_parameter(&"color", Vector3(0.1, 0.1, 0.5))

func _process(delta: float) -> void:
	radius_mesh.rotate_y(delta * (0.25 if time_left > TRIGGER_DELAY else -15.0))


func _physics_process(delta: float) -> void:
	if startup_timer <= STARTUP_DELAY:
		startup_timer += delta
		if startup_timer > STARTUP_DELAY:
			center_mesh.scale = Vector3.ONE * 1.25
			center_mesh.set_instance_shader_parameter(&"color", Vector3(0.4, 0.4, 0.1))
			create_tween().tween_property(radius_mesh, ^"scale", Vector3.ONE, EXPAND_DELAY).set_trans(Tween.TRANS_SPRING)
		return
	
	time_left -= delta
	if time_left > TRIGGER_DELAY:
		var players := Game.world.get_aoe_players(position, _radius * radius_mesh.scale.x)
		for player in players:
			if Game.world.has_line(position, player.position):
				player_triggered.rpc()
	
	if time_left <= 0.0:
		Game.world.create_explosion(position, _radius * radius_mesh.scale.x, damage, knockback)
		Util.remove_and_free(self)

@rpc("any_peer", "call_local", "reliable")
func player_triggered() -> void: time_left = TRIGGER_DELAY

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	state.linear_velocity *= 0.995

var _radius := 1.0
func set_radius(radius: float) -> void:
	_radius = radius
	scale = Vector3.ONE * radius

func update_display() -> void: pass # safety
