class_name PokerHandsBoard
extends Node3D
## VR board mirroring Balatro's Run Info -> Poker Hands page.

const W := 0.56
const H := 0.36
const TEXT := 0.0008
const GOLD := Color(0.96, 0.75, 0.15)
const RED := Color(0.996, 0.373, 0.333)

var embedded := false
var _content: Node3D
var _sig := ""


func _ready() -> void:
	if not embedded:
		_box(Vector3(W + 0.02, H + 0.02, 0.012), Vector3(0, 0, -0.008), _mat(Color(0.3, 0.12, 0.05), 0.5))
		_box(Vector3(W, H, 0.004), Vector3(0, 0, -0.001), _mat(Color(0.2, 0.24, 0.26), 0.8))
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(W + 0.02, H + 0.02, 0.02)
		shape.shape = bs
		body.add_child(shape)
		add_child(body)
	_content = Node3D.new()
	_content.name = "Content"
	add_child(_content)


func reaches(at: Vector3) -> bool:
	var p := global_transform.affine_inverse() * at
	return absf(p.x) < W * 0.5 + 0.03 and absf(p.y) < H * 0.5 + 0.03 and absf(p.z) < 0.08


func set_data(hands: Array) -> void:
	var sig := JSON.stringify(hands)
	if sig == _sig:
		return
	_sig = sig
	for child in _content.get_children():
		child.queue_free()
	_build(hands)


func _build(hands: Array) -> void:

	var tab_y := H * 0.5 - 0.035
	_box(
		Vector3(0.25, 0.034, 0.002),
		Vector3(0, tab_y, 0.003),
		_mat(RED, 0.7, 0.25),
		_content
	)
	_label(_content, "Poker Hands", 27, Color.WHITE, Vector3(0, tab_y, 0.005))

	var header_y := tab_y - 0.045
	_label(_content, "POKER HAND", 20, Color(0.75, 0.79, 0.82),
		Vector3(-0.19, header_y, 0.004), HORIZONTAL_ALIGNMENT_LEFT)
	_label(_content, "PLAYED", 20, Color(0.75, 0.79, 0.82),
		Vector3(0.19, header_y, 0.004), HORIZONTAL_ALIGNMENT_RIGHT)

	if hands.is_empty():
		_label(_content, "No poker hand data", 25, Color.WHITE, Vector3(0, 0, 0.004))
		return

	var rows_top := header_y - 0.035
	var rows_bottom := -H * 0.5 + 0.018
	var available_h := rows_top - rows_bottom
	var row_h := available_h / float(hands.size())
	var font_size := 19 if row_h >= 0.024 else 15
	for i in hands.size():
		var hand: Dictionary = hands[i]
		var row_y := rows_top - row_h * (float(i) + 0.5)
		var bg := Color(0.24, 0.28, 0.31) if i % 2 == 0 else Color(0.18, 0.22, 0.25)
		_box(
			Vector3(W - 0.025, row_h - 0.002, 0.0015),
			Vector3(0, row_y, 0.001),
			_mat(bg, 0.9),
			_content
		)
		_label(_content, str(hand.get("name", hand.get("key", "Unknown"))),
			font_size, Color.WHITE, Vector3(-0.19, row_y, 0.004),
			HORIZONTAL_ALIGNMENT_LEFT)
		_label(_content, str(int(hand.get("played", 0))),
			font_size + 1, GOLD, Vector3(0.19, row_y, 0.004),
			HORIZONTAL_ALIGNMENT_RIGHT)



func _label(parent: Node3D, value: String, size: int, colour: Color, pos: Vector3, alignment: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label3D:
	var l := Label3D.new()
	l.text = value
	l.font_size = size
	l.horizontal_alignment = alignment
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.pixel_size = TEXT
	l.outline_size = 6
	l.outline_modulate = Color(0, 0, 0, 0.6)
	l.modulate = colour
	l.position = pos
	parent.add_child(l)
	return l


func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	(parent if parent != null else self).add_child(mi)
	return mi


func _mat(colour: Color, rough: float, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = colour
		m.emission_energy_multiplier = glow
	return m
