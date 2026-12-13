class_name HUD
extends CanvasLayer

@onready var hurt_visual: Panel = $hurt_visual as Panel

@onready var crosshairs: Control = $crosshairs as Control
@onready var crosshair: TextureRect = $crosshairs/crosshair as TextureRect
@onready var reloading: TextureRect = $crosshairs/reloading as TextureRect
@onready var hit_marker: TextureRect = $hit_marker as TextureRect
@onready var hit_marker_invul: TextureRect = $hit_marker_invul as TextureRect

# i dont like this
@onready var spelldraw: SpellDraw = (func()->Node:var sd:=$spell_draw;sd.set_script(SpellDraw);(sd as SpellDraw).hud=self;return sd).call() as SpellDraw

@onready var ptracker: PlayerTracker = (func()->Node:var pt:=$player_tracker;pt.set_script(PlayerTracker);return pt).call() as PlayerTracker

@onready var chatbox: RichTextLabel = $chat/chatbox as RichTextLabel
var chatduration: Array[float] = []

@onready var gun_debug: RichTextLabel = $gun/gun_debug as RichTextLabel

@onready var health: ProgressBar = $stats/health as ProgressBar
@onready var armor: ProgressBar = $stats/armor as ProgressBar
@onready var stam_true: ProgressBar = $stats/stam_true as ProgressBar
@onready var stam_round: ProgressBar = $stats/stam_round as ProgressBar

@onready var debug: RichTextLabel = $debug as RichTextLabel

@onready var win_lose_display: TextureRect = $win_lose_display as TextureRect
@onready var wl_lose: Label = $win_lose_display/lose as Label
@onready var wl_win: Label = $win_lose_display/win as Label

@onready var info_holder: Control = $info_holder as Control
@onready var info: Info = $info_holder/info as Info


const SPELL_READY := &"[color=#cfc]"
const SPELL_WAITING := &"[color=#caa]"


var player: Player
var hurt_timer: float = -1.0
var hit_marker_timer: float = -1.0
var hit_marker_invul_timer: float = -1.0
var win_lose_timer: float = -1.0
var is_win: bool = true


func _ready() -> void:
	player = get_parent().get_parent() as Player


func _process(delta: float) -> void:
	spelldraw.queue_redraw()
	ptracker.queue_redraw()
	hurt_timer -= delta
	hit_marker_timer -= delta
	hit_marker_invul_timer -= delta
	win_lose_timer -= delta
	
	# hurt indicator
	hurt_visual.visible = (hurt_timer >= 0.0)
	hurt_visual.modulate = Color.RED.lerp(Color.LIGHT_STEEL_BLUE, player.armor*0.85 / player.armor_density.value)
	
	# crosshairs
	crosshairs.rotation = (player.gun.fire_timer * (PI/2.0)) \
			if !player.gun.reload else \
			(player.gun.reload*PI / player.procgun.reload_time.value)
	crosshair.modulate = Color(1.0, 1.0, 1.0, 0.86)
	crosshair.visible = !player.gun.reload
	reloading.visible = player.gun.reload
	hit_marker.visible = (hit_marker_timer >= 0.0)
	hit_marker_invul.visible = (hit_marker_invul_timer >= 0.0)
	if hit_marker.visible: hit_marker.scale = Vector2.ONE * (1.5 - hit_marker_timer**2*10.0)
	if player.gun.fire_timer != 1.0:
		crosshair.modulate = Color(0.5, 0.65, 1.0, 1.0)
	
	# stats
	health.value = player.health
	health.max_value = player.max_health.value
	armor.value = player.armor
	armor.max_value = player.armor_density.value
	stam_true.value = player.stamina*100.0 / player.max_stamina.value
	stam_round.value = floorf(player.stamina)*100.0 / player.max_stamina.value
	
	# debug
	var perf := Performance.get_monitor(Performance.TIME_PROCESS) * 1000
	debug.text = "(%03.2f) %03.0f/%03.0f FPS\n%03.2f UPS\n%s Wins" %\
		[perf, Engine.get_frames_per_second(), 1000/perf, player.velocity.length(), Network.players[player.uuid].wins]
	
	# gun debug
	gun_debug.text = "%s / %s" % [player.gun.clip, player.procgun.clip_size.value_int]
	
	# win lose text
	win_lose_display.visible = (win_lose_timer >= 0.0 && win_lose_timer <= 3.0)
	wl_win.visible = is_win
	wl_lose.visible = !is_win
	
	# chat messages
	var remove_count := 0
	for i in chatduration.size():
		chatduration[i] -= delta
		if chatduration[i] <= 0.0: remove_count += 1
	if remove_count:
		chatduration = chatduration.slice(remove_count) as Array[float]
		chatbox.text = &"\n".join(chatbox.text.split(&"\n").slice(remove_count))
	
	if Input.is_action_pressed(&"view_info"):
		if Input.is_action_just_pressed(&"view_info"): info.swap_to_player(Game.player.uuid)
		info_holder.visible = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		info_holder.visible = false
		Input.mouse_mode = Game.mouse_fallback


func add_chat_message(msg: String, duration: float = 10.0) -> void:
	Console.print("[chat] " + msg)
	if chatbox.text: chatbox.text += &"\n"+msg
	else: chatbox.text += msg
	chatduration.append(duration)


class SpellDraw extends Control:
	var hud: HUD
	
	func _draw() -> void:
		var cntr := size / 2.0
		
		draw_spell(cntr, hud.player.spell_1.charges, Vector2.LEFT, Color.SKY_BLUE, Color.DARK_CYAN)
		draw_spell(cntr, hud.player.spell_2.charges, Vector2.RIGHT, Color.SKY_BLUE, Color.DARK_MAGENTA)
	
	func draw_spell(cntr: Vector2, charges: float, dir: Vector2, inside: Color, outside: Color) -> void:
		var s1c := floori(charges)
		var s1p := fmod(charges, 1)
		var s1t := s1c + ceili(s1p)
		var p := dir.rotated((1.0-s1t)*0.25 / 2.0)
		for i in s1t:
			if s1p && i == 0:
				var s1cp := s1p * 0.75 + 0.15
				draw_circle(cntr + p*56.0, 6.0*s1cp, outside)
				draw_circle(cntr + p*56.0, 3.0*s1cp, inside)
			else:
				draw_circle(cntr + p*56.0, 7.0, outside)
				draw_circle(cntr + p*56.0, 5.0, inside)
			p = p.rotated(0.25)



class PlayerTracker extends Control:
	var players: Array[Network.PlayerInfo]
	
	func _draw() -> void:
		if !players:
			for player: Network.PlayerInfo in Network.players.values() as Array[Network.PlayerInfo]:
				players.append(player)
		
		var cntr := size / 2.0
		var radius := minf(size.x, size.y) * 0.45
		var facing := -Game.player.camera.global_basis.z
		var ortho := Game.player.camera.global_basis.x
		var biortho := Game.player.camera.global_basis.y
		
		for player in players:
			if !player.linked_player\
				|| player.linked_player == Game.player\
				|| player.linked_player.is_spectator: continue
			
			var dir := player.linked_player.global_position - Game.player.global_position
			var dist := dir.length()
			dir /= dist
			
			var dot := facing.dot(dir)
			if dot >= 0.75: continue
			dir -= dot*facing
			
			var angle := dir.angle_to(ortho) * signf(-dir.dot(biortho))
			var pos := cntr + Vector2.RIGHT.rotated(angle) * radius
			@warning_ignore("shadowed_variable_base_class")
			var scale := 3.0 - (2.0*Util.hp(dist, 16.0))
			var alpha := (1.0 - dot/0.75)
			
			draw_set_transform(pos, angle, Vector2.ONE * scale)
			var color := player.color
			draw_player(color, alpha ** 2.0)
	
	
	const POINTS: PackedVector2Array = [Vector2(-12, 0), Vector2(0, -12) , Vector2(24, 0), Vector2(0, 12), Vector2(-12, 0)]
	var outline := Color.GHOST_WHITE
	func draw_player(color: Color, alpha: float) -> void:
		color.a = alpha
		outline.a = alpha
		draw_polyline(POINTS, outline, 6, true)
		draw_polyline(POINTS, color, 4, true)
