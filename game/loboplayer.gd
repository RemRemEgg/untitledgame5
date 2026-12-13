class_name LoboPlayer
extends Player

func _init() -> void: pass

func set_data(data: Network.PlayerInfo) -> void:
	player_model = $player_model as PlayerModel
	
	var mat := player_model.material as StandardMaterial3D
	nametag_color = set_material_colors(mat, data.color)
	
	nametag = $nametag as Label3D
	nametag.text = data.name
	nametag.modulate = nametag_color
	uuid = data.uuid
	camera = $camera as Camera3D
	
	Util.remove_and_free(camera.get_node(^"hud"))
	Util.remove_and_free(camera.get_node(^"ui3d_container"))


func _ready() -> void:
	Network.add_proj_spawner(proj_spawner)

func _process(_delta: float) -> void: pass

func _physics_process(delta: float) -> void:
	move_and_collide(velocity * 0.85 * delta)


func _input(_event: InputEvent) -> void: pass
func _unhandled_input(_event: InputEvent) -> void: pass
func _unhandled_key_input(_event: InputEvent) -> void: pass
