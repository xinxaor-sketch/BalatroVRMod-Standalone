class_name RerollLever
extends Node3D
## A little slot machine at one end of the joker board. In the shop, grab the red ball with a grip
## and pull the lever down: the reels spin and the shop rerolls. The price of the next reroll is
## shown on the front; when you can't afford it the machine goes dark and the lever is stiff.

signal pulled

const GRAB_RADIUS := 0.1          # (metres round the ball where a grip takes hold of it)
const BALL_RADIUS := 0.018        # the red ball (big: easy to hit)
const BLINK_TIME := 0.45          # a hand reaching the ball: it flashes three times
const GLOW := 0.25                # the ball's glow at rest ...
const GLOW_NEAR := 0.8            # ... while a hand is within reach ...
const GLOW_FLASH := 3.0           # ... and in a flash
const PULL_ANGLE := 55.0          # degrees down that count as a pull
const MAX_ANGLE := 75.0

var _arm: Node3D                  # pivot of the lever
var _ball: MeshInstance3D
var _price: Label3D
var _reels: Array[MeshInstance3D] = []
var _screen_mat: StandardMaterial3D
var _hand: Node3D
var _angle := 0.0                 # current pull, degrees
var _fired := false
var _spin := 0.0                  # reel spin left (seconds)
var _enabled := false
var rainbow := false               # achievement reward "Lever Frenzy": the cabinet flashes in rainbow colours while the reels spin
var _cabinet: StandardMaterial3D
var hands: Array = []              # the hands that can reach for the ball (it flashes when one gets there)
var _near := false
var _blink := 0.0

const REEL_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform float offset = 0.0;
uniform float lit = 1.0;
void fragment() {
	float y = UV.y + offset;
	float sym = floor(y * 3.0);
	float h = fract(sin(sym * 12.9898) * 43758.5453);
	vec3 col = h < 0.25 ? vec3(0.72, 0.08, 0.16) : (h < 0.5 ? vec3(0.10, 0.16, 0.42) : (h < 0.75 ? vec3(0.92, 0.62, 0.16) : vec3(0.08, 0.38, 0.25)));
	float cx = abs(UV.x - 0.5);
	float cy = abs(fract(y * 3.0) - 0.5);
	float card_edge = smoothstep(0.49, 0.45, max(cx, cy));
	float pip = smoothstep(0.19, 0.14, length(vec2(cx, cy)));
	vec3 paper = vec3(0.97, 0.92, 0.78);
	vec3 face = mix(paper, col, pip);
	ALBEDO = mix(vec3(0.025, 0.018, 0.025), face, card_edge) * (0.35 + 0.85 * lit);
}
"""


func _ready() -> void:
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.19, 0.025, 0.055) # deep Balatro burgundy
	red.roughness = 0.28
	red.metallic = 0.18
	_cabinet = red
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.95, 0.68, 0.25)
	gold.metallic = 0.78
	gold.roughness = 0.22
	gold.emission_enabled = true
	gold.emission = Color(0.95, 0.48, 0.12)
	gold.emission_energy_multiplier = 0.22
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.035, 0.025, 0.045)
	dark.roughness = 0.22
	var felt := StandardMaterial3D.new()
	felt.albedo_color = Color(0.055, 0.16, 0.12)
	felt.roughness = 0.82
	var ivory := StandardMaterial3D.new()
	ivory.albedo_color = Color(0.96, 0.91, 0.76)
	ivory.roughness = 0.72

	_box(Vector3(0.1, 0.11, 0.07), Vector3(0, 0.055, 0), red) # cabinet body
	_box(Vector3(0.104, 0.008, 0.074), Vector3(0, 0.112, 0), gold) # crown trim
	_box(Vector3(0.094, 0.004, 0.072), Vector3(0, 0.018, 0), gold) # bottom trim
	_box(Vector3(0.086, 0.047, 0.004), Vector3(0, 0.07, 0.036), gold) # reel surround
	_box(Vector3(0.078, 0.039, 0.003), Vector3(0, 0.07, 0.0385), dark) # inset window
	# Small title plaque, like the face of a vintage card-game cabinet.
	_box(Vector3(0.074, 0.018, 0.004), Vector3(0, 0.132, 0.025), gold)
	_box(Vector3(0.069, 0.014, 0.002), Vector3(0, 0.132, 0.028), dark)
	var title := Label3D.new()
	title.text = "BALATRO"
	title.font_size = 32
	title.pixel_size = 0.00042
	title.modulate = Color(1.0, 0.82, 0.42)
	title.outline_size = 5
	title.outline_modulate = Color(0.08, 0.025, 0.035)
	title.position = Vector3(0, 0.132, 0.030)
	add_child(title)
	# Four tiny brass corner studs give the front a finished, crafted look.
	for x in [-0.044, 0.044]:
		for y in [0.025, 0.105]:
			var stud := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.0025
			sphere.height = 0.005
			stud.mesh = sphere
			stud.material_override = gold
			stud.position = Vector3(x, y, 0.040)
			add_child(stud)
	var shader := Shader.new()
	shader.code = REEL_SHADER
	for i in 3:
		var reel := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.024, 0.036)
		reel.mesh = quad
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("offset", float(i) * 0.37)
		reel.material_override = m
		reel.position = Vector3(-0.026 + i * 0.026, 0.07, 0.042)
		add_child(reel)
		_reels.append(reel)
	# price display under the window
	_screen_mat = StandardMaterial3D.new()
	_screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_screen_mat.albedo_color = Color(0.025, 0.055, 0.045)
	_screen_mat.emission_enabled = true
	_screen_mat.emission = Color(0.025, 0.11, 0.065)
	_screen_mat.emission_energy_multiplier = 0.35
	_box(Vector3(0.066, 0.023, 0.004), Vector3(0, 0.027, 0.0365), gold)
	_box(Vector3(0.061, 0.018, 0.003), Vector3(0, 0.027, 0.039), _screen_mat)
	_price = Label3D.new()
	_price.text = "REROLL"
	_price.font_size = 30
	_price.pixel_size = 0.00042
	_price.outline_size = 4
	_price.outline_modulate = Color(0.005, 0.025, 0.015)
	_price.modulate = Color(0.55, 1.0, 0.68)
	_price.position = Vector3(0, 0.027, 0.041)
	add_child(_price)
	# Suit marks on the lower fascia, echoing Balatro's playing-card identity.
	var suit_names := ["♠", "♥", "♦", "♣"]
	var suit_colours := [Color(0.72, 0.82, 1.0), Color(0.95, 0.18, 0.24),
		Color(0.95, 0.48, 0.16), Color(0.25, 0.78, 0.48)]
	for i in suit_names.size():
		var suit := Label3D.new()
		suit.text = suit_names[i]
		suit.font_size = 24
		suit.pixel_size = 0.00038
		suit.outline_size = 3
		suit.outline_modulate = Color(0.04, 0.015, 0.025)
		suit.modulate = suit_colours[i]
		suit.position = Vector3(-0.029 + i * 0.019, 0.006, 0.037)
		add_child(suit)
	# the lever on the right side: pivot at mid height, arm up, red ball on top
	_arm = Node3D.new()
	_arm.position = Vector3(0.058, 0.06, 0)
	add_child(_arm)
	var rod := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.004
	cyl.bottom_radius = 0.004
	cyl.height = 0.08
	rod.mesh = cyl
	rod.material_override = gold
	rod.position = Vector3(0.006, 0.04, 0)
	_arm.add_child(rod)
	_ball = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = BALL_RADIUS
	sphere.height = BALL_RADIUS * 2.0
	_ball.mesh = sphere
	var ball_mat := StandardMaterial3D.new()
	ball_mat.albedo_color = Color(0.82, 0.035, 0.12)
	ball_mat.metallic = 0.12
	ball_mat.roughness = 0.18
	ball_mat.emission_enabled = true
	ball_mat.emission = Color(0.95, 0.025, 0.08)
	ball_mat.emission_energy_multiplier = GLOW
	_ball.material_override = ball_mat
	_ball.position = Vector3(0.006, 0.08 + BALL_RADIUS * 0.6, 0) # (on top of the rod)
	_arm.add_child(_ball)
	_box(Vector3(0.012, 0.02, 0.02), Vector3(0.053, 0.06, 0), gold) # hinge


## Left-handed mode: the lever moves to the machine's left side, towards the left (pointing) hand.
func set_mirrored(on: bool) -> void:
	if _arm == null:
		return
	var s := -1.0 if on else 1.0
	_arm.position.x = 0.058 * s
	for c in _arm.get_children():
		(c as Node3D).position.x = 0.006 * s


func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


## In the shop or not, can the player pay, and what the next reroll costs.
## Achievement reward "One-Armed Bandit": a golden knob (main.gd adds the coin sound).
## "One-Armed Bandit" reward: the lever's ball in the chosen colour (alpha 0: the normal red).
func set_metal(colour: Color) -> void:
	var m := _ball.material_override as StandardMaterial3D
	var on := colour.a > 0.0
	var c := colour if on else Color(0.9, 0.08, 0.1)
	m.albedo_color = c
	m.emission = c
	m.metallic = 0.85 if on else 0.0


func set_shop(open: bool, can_afford: bool, cost: int) -> void:
	_enabled = open and can_afford
	_price.text = ("$%d" % cost) if open else "REROLL"
	_price.modulate = Color(0.3, 1.0, 0.5) if _enabled else Color(0.5, 0.2, 0.2)
	for reel in _reels:
		(reel.material_override as ShaderMaterial).set_shader_parameter("lit", 1.0 if open else 0.2)


func try_grab(hand: Node3D) -> bool:
	if _hand != null or hand.global_position.distance_to(_ball.global_position) > GRAB_RADIUS:
		return false
	_hand = hand
	_fired = false
	return true


func release(hand: Node3D) -> void:
	if hand == _hand:
		_hand = null


func holds(hand: Node3D) -> bool:
	return hand == _hand


## A hand coming within reach of the ball: it flashes, then glows a little while the hand stays.
func _show_reach(delta: float) -> void:
	var near := false
	if _hand == null and is_visible_in_tree():
		for h in hands:
			if h == null or not is_instance_valid(h) or not (h as Node3D).is_inside_tree():
				continue
			if (h as Node3D).global_position.distance_to(_ball.global_position) <= GRAB_RADIUS:
				near = true
	if near and not _near:
		_blink = BLINK_TIME
	_near = near
	var glow := GLOW_NEAR if near else GLOW
	if _blink > 0.0:
		_blink -= delta
		glow = GLOW_FLASH if int(_blink / (BLINK_TIME / 6.0)) % 2 == 1 else GLOW # (starts with a flash)
	(_ball.material_override as StandardMaterial3D).emission_energy_multiplier = glow


func _process(delta: float) -> void:
	_show_reach(delta)
	if _hand != null and is_instance_valid(_hand):
		# the lever follows the hand: how far down (around the pivot, in the machine's side plane)
		var local := _arm.get_parent_node_3d().to_local(_hand.global_position) - _arm.position
		var down := rad_to_deg(atan2(local.z, local.y)) # 0 = upright, + = pulled towards the player
		var limit := MAX_ANGLE if _enabled else 12.0 # stiff when there is no reroll to buy
		_angle = clampf(down, 0.0, limit)
		if _angle >= PULL_ANGLE and not _fired and _enabled:
			_fired = true
			_spin = 1.0
			pulled.emit()
	else:
		_angle = move_toward(_angle, 0.0, delta * 260.0) # springs back up
	_arm.rotation_degrees.x = _angle
	if rainbow and _cabinet != null:
		var on := _spin > 0.0
		_cabinet.emission_enabled = on
		if on:
			var c := Color.from_hsv(fmod(Time.get_ticks_msec() / 1000.0 * 2.5, 1.0), 0.85, 1.0)
			_cabinet.albedo_color = c
			_cabinet.emission = c
			_cabinet.emission_energy_multiplier = 1.2
		else:
			_cabinet.albedo_color = Color(0.7, 0.08, 0.1)
	if _spin > 0.0:
		_spin -= delta
		for i in _reels.size():
			var m := _reels[i].material_override as ShaderMaterial
			m.set_shader_parameter("offset", float(m.get_shader_parameter("offset")) + delta * (4.0 + i * 1.5) * _spin)
