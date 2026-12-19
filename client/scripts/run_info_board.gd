class_name RunInfoBoard
extends Node3D

const PokerHandsBoardScript = preload("res://scripts/poker_hands_board.gd")
const PAGE_TOGGLE_ID := 900001
const WRIST_MENU_TOGGLE_ID := 900002
const MEDAL_ID_BASE := 910000        # target ids of the boss medals (kind "boss_medal"), one per medal
const MEDAL_SIZE := 0.056
const MEDAL_GAP := 0.012
const MAX_MEDALS := 12
## The game's Run Info (its "Blinds" page) as a board of its own that stays up during the run: the
## ante's Small Blind, Big Blind and boss side by side, each with its state (Current / Upcoming /
## Defeated / Skipped), the score it needs, its reward, the boss rule and the tag for skipping it.
## No Select / Skip buttons: on the game's own blind select the board is not shown at all.
## It can be gripped and put anywhere (like the play stand), or moved with Adjust VR Layout.
## Origin = the middle of the board, its face (+z) towards the player.

const W := 0.56                      # the board
const H := 0.36
const COL_W := 0.172                 # one blind's column
const GAP := 0.008
const TEXT := 0.0004                 # pixel size of the small texts
const STATE_COLOURS := {             # as the game's Run Info colours them
	"Current": Color(0.996, 0.373, 0.333), "Upcoming": Color(0.992, 0.635, 0.0),
	"Defeated": Color(0.5, 0.5, 0.5), "Skipped": Color(0.0, 0.58, 1.0),
}
const RED := Color(0.996, 0.373, 0.333)
const GOLD := Color(0.96, 0.75, 0.15)

var _sig := ""
var _blinds: Array = []
var _faces := []                     # [Node3D for the chip art, sprite ref] per blind and tag


func _ready() -> void:
	_box(Vector3(W + 0.02, H + 0.02, 0.012), Vector3(0, 0, -0.008), _mat(Color(0.3, 0.12, 0.05), 0.5)) # wooden frame
	_box(Vector3(W, H, 0.004), Vector3(0, 0, -0.001), _mat(Color(0.2, 0.24, 0.26), 0.8)) # the dark board
	_box(Vector3(0.03, 0.12, 0.012), Vector3(0, -H * 0.5 - 0.06, -0.012), _mat(Color(0.3, 0.12, 0.05), 0.5)) # a little post below
	_box(Vector3(0.14, 0.012, 0.08), Vector3(0, -H * 0.5 - 0.12, -0.012), _mat(Color(0.3, 0.12, 0.05), 0.5)) # and its foot
	var body := StaticBody3D.new() # (only so the pointer beam stops on it, like on the other boards)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(W + 0.02, H + 0.02, 0.02)
	shape.shape = bs
	body.add_child(shape)
	add_child(body)
	_content = Node3D.new()
	add_child(_content)
	var poker: Variant = PokerHandsBoardScript.new()
	poker.embedded = true
	poker.name = "PokerHandsPage"
	add_child(poker)
	_poker_page = poker
	
	# Red side tab: its visual is grouped so it can squash and spring back when clicked.
	_toggle_visual = Node3D.new()
	_toggle_visual.name = "PageToggleVisual"
	_toggle_visual.position = Vector3(W * 0.5 + 0.019, H * 0.5 - 0.055, 0.012)
	add_child(_toggle_visual)
	_box(Vector3(0.038, 0.105, 0.014), Vector3.ZERO, _mat(RED, 0.65, 0.35), _toggle_visual)
	_toggle_label = _label(_toggle_visual, ">", 38, Color.WHITE, Vector3(0, 0, 0.009))
	var toggle_body := StaticBody3D.new()
	toggle_body.name = "PageToggle"
	toggle_body.set_meta("target_id", PAGE_TOGGLE_ID)
	toggle_body.set_meta("kind", "board_toggle")
	var toggle_shape := CollisionShape3D.new()
	var toggle_box := BoxShape3D.new()
	toggle_box.size = Vector3(0.05, 0.12, 0.035)
	toggle_shape.shape = toggle_box
	toggle_body.position = Vector3(W * 0.5 + 0.019, H * 0.5 - 0.055, 0.012)
	toggle_body.add_child(toggle_shape)
	add_child(toggle_body)

	# Green button just below the red page switch: opens/closes the wrist menu.
	_menu_toggle_visual = Node3D.new()
	_menu_toggle_visual.name = "WristMenuToggleVisual"
	_menu_toggle_visual.position = Vector3(W * 0.5 + 0.019, 0.005, 0.012)
	add_child(_menu_toggle_visual)
	_box(Vector3(0.038, 0.105, 0.014), Vector3.ZERO,
		_mat(Color(0.12, 0.72, 0.30), 0.65, 0.35), _menu_toggle_visual)
	_label(_menu_toggle_visual, "≡", 38, Color.WHITE, Vector3(0, 0, 0.009))
	var menu_body := StaticBody3D.new()
	menu_body.name = "WristMenuToggle"
	menu_body.set_meta("target_id", WRIST_MENU_TOGGLE_ID)
	menu_body.set_meta("kind", "wrist_menu_toggle")
	var menu_shape := CollisionShape3D.new()
	var menu_box := BoxShape3D.new()
	menu_box.size = Vector3(0.05, 0.12, 0.035)
	menu_shape.shape = menu_box
	menu_body.position = _menu_toggle_visual.position
	menu_body.add_child(menu_shape)
	add_child(menu_body)
	_build_medal_holder()
	_apply_page_visibility()


var _content: Node3D
var _medal_root: Node3D              # the medals of the defeated bosses, on a rail above the board
var _medals: Array = []              # one Dictionary per defeated boss: name, desc, ante, sprite, colour
var _medal_faces := []               # like _faces, for the medals (their art may arrive late)
var _medal_tip: Node3D               # the little card that describes the medal the laser rests on
var _medal_tip_bg: MeshInstance3D
var _medal_tip_desc: Label3D
var _medal_pivots: Array = []        # one Node3D per medal: it turns a little on itself
var _medal_time := 0.0
var _medal_tip_idx := -1
var _poker_page
var _page_poker := false
var _toggle_label: Label3D
var _toggle_visual: Node3D
var _toggle_tween: Tween
var _menu_toggle_visual: Node3D
var _menu_toggle_tween: Tween


## The blinds from the mod (state "run_blinds") and the ante. Rebuilt only when something changed;
## the pictures are put on every time (an atlas may only have arrived since).
func set_data(blinds: Array, ante: int) -> void:
	var sig := JSON.stringify([blinds, ante])
	if sig != _sig:
		_sig = sig
		_blinds = blinds
		_build(ante)
	for f in _faces:
		var sprite = f[1]
		var mat: StandardMaterial3D = null
		if sprite is Dictionary:
			mat = CardArt.material(sprite.get("atlas"), sprite.get("pos"))
		CardArt.apply_layers(f[0], [mat] if mat != null else [], f[2], 0.0, 0.0004, 1)
	_refresh_medal_art()


## Whether a hand is at the board (to grip it).
func reaches(at: Vector3) -> bool:
	var p := global_transform.affine_inverse() * at
	return absf(p.x) < W * 0.5 + 0.03 and absf(p.y) < H * 0.5 + 0.03 and absf(p.z) < 0.08



func set_poker_data(hands: Array) -> void:
	if _poker_page != null:
		_poker_page.set_data(hands)


func toggle_page() -> void:
	_page_poker = not _page_poker
	if _toggle_label != null:
		_toggle_label.text = "<" if _page_poker else ">"
	_bounce_toggle()
	_apply_page_visibility()


func _bounce_toggle() -> void:
	if _toggle_visual == null or not is_instance_valid(_toggle_visual):
		return
	if _toggle_tween != null and _toggle_tween.is_running():
		_toggle_tween.kill()
	_toggle_visual.scale = Vector3.ONE
	_toggle_visual.rotation = Vector3.ZERO
	_toggle_tween = create_tween()
	_toggle_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toggle_tween.tween_property(_toggle_visual, "scale", Vector3(0.78, 0.88, 1.12), 0.075)
	_toggle_tween.tween_property(_toggle_visual, "scale", Vector3(1.10, 1.08, 0.96), 0.12)
	_toggle_tween.tween_property(_toggle_visual, "scale", Vector3.ONE, 0.10)


func bounce_wrist_menu_toggle() -> void:
	if _menu_toggle_visual == null or not is_instance_valid(_menu_toggle_visual):
		return
	if _menu_toggle_tween != null and _menu_toggle_tween.is_running():
		_menu_toggle_tween.kill()
	_menu_toggle_visual.scale = Vector3.ONE
	_menu_toggle_visual.rotation = Vector3.ZERO
	_menu_toggle_tween = create_tween()
	_menu_toggle_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_menu_toggle_tween.tween_property(_menu_toggle_visual, "scale", Vector3(0.78, 0.88, 1.12), 0.075)
	_menu_toggle_tween.tween_property(_menu_toggle_visual, "scale", Vector3(1.10, 1.08, 0.96), 0.12)
	_menu_toggle_tween.tween_property(_menu_toggle_visual, "scale", Vector3.ONE, 0.10)


func _apply_page_visibility() -> void:
	if _content != null:
		_content.visible = not _page_poker
	if _poker_page != null:
		_poker_page.visible = _page_poker


## ---- Medals of the defeated bosses ----------------------------------------------------------
## One small round medal per boss beaten in this run, in a row above the board. They stay for the
## whole run and turn a little on themselves. Point the laser at one and a card appears with the
## boss's effect (only that).

## Adds a medal for a beaten boss (blind = the game's blind dictionary: desc, sprite, colour).
## round_no = the game's round counter at that moment (it only grows during a run).
func add_medal(blind: Dictionary, round_no: int) -> void:
	if _medals.size() >= MAX_MEDALS:
		return
	_medals.append({
		"desc": str(blind.get("desc", "")).replace("\n", " "), "round": round_no,
		"sprite": blind.get("sprite"), "colour": blind.get("colour"),
	})
	_rebuild_medals()


## A new run (or none): the medals are gone.
func clear_medals() -> void:
	if _medals.is_empty():
		return
	_medals.clear()
	_rebuild_medals()


func medal_count() -> int:
	return _medals.size()


## The game's round counter when the last boss was beaten (0 without medals).
func last_medal_round() -> int:
	return int((_medals[-1] as Dictionary).get("round", 0)) if not _medals.is_empty() else 0


func _process(delta: float) -> void:
	if _medal_pivots.is_empty():
		return
	_medal_time += delta
	for i in _medal_pivots.size():
		var pv = _medal_pivots[i]
		if is_instance_valid(pv):
			(pv as Node3D).rotation.y = sin(_medal_time * 1.1 + i * 0.9) * 0.5 # about 30 degrees each way


func _build_medal_holder() -> void:
	_medal_root = Node3D.new()
	_medal_root.name = "BossMedals"
	add_child(_medal_root)
	# the card that shows a medal's effect (hidden until the laser rests on one)
	_medal_tip = Node3D.new()
	_medal_tip.name = "BossMedalTip"
	_medal_tip.visible = false
	add_child(_medal_tip)
	_medal_tip_bg = _box(Vector3(0.28, 0.05, 0.004), Vector3.ZERO, _mat(Color(0.1, 0.12, 0.14), 0.8), _medal_tip)
	_medal_tip_desc = _label(_medal_tip, "", 36, Color(1, 1, 1, 0.95), Vector3.ZERO, 0.26)
	_medal_tip_desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _medal_pos(i: int) -> Vector3:
	var n := _medals.size()
	var x := (i - (n - 1) * 0.5) * (MEDAL_SIZE + MEDAL_GAP)
	return Vector3(x, H * 0.5 + 0.012 + MEDAL_SIZE * 0.5, 0.007)


func _rebuild_medals() -> void:
	for c in _medal_root.get_children():
		c.queue_free()
	_medal_faces.clear()
	_medal_pivots.clear()
	_medal_tip_idx = -1
	_medal_tip.visible = false
	for i in _medals.size():
		var m: Dictionary = _medals[i]
		var pos := _medal_pos(i)
		var bc := Color(0.2, 0.3, 0.6)
		var c = m.get("colour")
		if c is Array and (c as Array).size() >= 3:
			bc = Color(float(c[0]), float(c[1]), float(c[2]))
		# the medal turns around its own vertical axis: everything of it hangs on this pivot
		var pivot := Node3D.new()
		pivot.position = pos
		_medal_root.add_child(pivot)
		_medal_pivots.append(pivot)
		var rim := MeshInstance3D.new() # a gold edge
		var rim_mesh := CylinderMesh.new()
		rim_mesh.top_radius = MEDAL_SIZE * 0.55
		rim_mesh.bottom_radius = MEDAL_SIZE * 0.55
		rim_mesh.height = 0.004
		rim.mesh = rim_mesh
		rim.rotation_degrees.x = 90.0
		rim.position = Vector3(0, 0, -0.006)
		rim.material_override = _mat(GOLD, 0.35, 0.25)
		pivot.add_child(rim)
		var disc := MeshInstance3D.new() # in the boss's colour
		var cyl := CylinderMesh.new()
		cyl.top_radius = MEDAL_SIZE * 0.45
		cyl.bottom_radius = MEDAL_SIZE * 0.45
		cyl.height = 0.003
		disc.mesh = cyl
		disc.rotation_degrees.x = 90.0
		disc.position = Vector3(0, 0, -0.004)
		disc.material_override = _mat(bc, 0.6, 0.3)
		pivot.add_child(disc)
		var face := Node3D.new() # the boss's chip, in front
		pivot.add_child(face)
		_medal_faces.append([face, m.get("sprite"), Vector2.ONE * MEDAL_SIZE])
		# the body the laser stops on (it does not turn; main.gd shows the card on hover)
		var body := StaticBody3D.new()
		body.name = "BossMedal%d" % i
		body.set_meta("target_id", MEDAL_ID_BASE + i)
		body.set_meta("kind", "boss_medal")
		body.position = pos
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(MEDAL_SIZE * 1.1, MEDAL_SIZE * 1.1, 0.03)
		shape.shape = bs
		body.add_child(shape)
		_medal_root.add_child(body)
	_refresh_medal_art()


func _refresh_medal_art() -> void:
	for f in _medal_faces:
		var sprite = f[1]
		var mat: StandardMaterial3D = null
		if sprite is Dictionary:
			mat = CardArt.material(sprite.get("atlas"), sprite.get("pos"))
		CardArt.apply_layers(f[0], [mat] if mat != null else [], f[2], 0.0, 0.0004, 1)


## The laser rests on a medal (target id) or on nothing / something else (-1): show or hide its card.
func medal_hover(target_id: int) -> void:
	var idx := target_id - MEDAL_ID_BASE if target_id >= MEDAL_ID_BASE and target_id < MEDAL_ID_BASE + MAX_MEDALS else -1
	if idx >= _medals.size():
		idx = -1
	if idx == _medal_tip_idx:
		return
	_medal_tip_idx = idx
	if idx < 0:
		_medal_tip.visible = false
		return
	var desc := str((_medals[idx] as Dictionary).get("desc", ""))
	if desc == "":
		desc = "No special effect."
	_medal_tip_desc.text = desc
	var lines := ceilf(desc.length() / 30.0)
	var h := 0.03 + 0.0175 * lines
	(_medal_tip_bg.mesh as BoxMesh).size = Vector3(0.28, h, 0.004)
	var base := _medal_pos(idx)
	var bottom := base.y + MEDAL_SIZE * 0.5 + 0.012
	_medal_tip.position = Vector3(clampf(base.x, -W * 0.5 + 0.14, W * 0.5 - 0.14), bottom + h * 0.5, 0.02)
	_medal_tip_desc.position = Vector3(0, 0, 0.004)
	_medal_tip.visible = true


func _build(ante: int) -> void:
	for c in _content.get_children():
		c.queue_free()
	_faces.clear()
	_label(_content, "RUN INFO  -  ANTE %d" % ante if ante > 0 else "RUN INFO", 44, Color(1, 1, 1), Vector3(0, H * 0.5 - 0.02, 0.003))
	var n := _blinds.size()
	for i in n:
		var x := (i - (n - 1) * 0.5) * (COL_W + GAP)
		_column(_blinds[i], Vector3(x, -0.012, 0.0))


func _column(b: Dictionary, at: Vector3) -> void:
	var col := Node3D.new()
	col.position = at
	_content.add_child(col)
	var state := str(b.get("state", ""))
	var shown := "Current" if state == "Select" else state # (the game shows the next blind to play as Current too)
	var done := shown == "Defeated" or shown == "Skipped"
	var grey := Color(0.6, 0.6, 0.6)
	var top := H * 0.5 - 0.052
	_box(Vector3(COL_W, H - 0.07, 0.003), Vector3(0, -0.025, 0.0015), _mat(Color(0.14, 0.17, 0.18), 0.8), col)
	# the state, like the game's Run Info: a coloured strip on top
	var sc: Color = STATE_COLOURS.get(shown, Color(0.5, 0.5, 0.5))
	_box(Vector3(COL_W - 0.02, 0.024, 0.002), Vector3(0, top, 0.004), _mat(sc, 0.8, 0.5), col)
	_label(col, shown, 40, Color(1, 1, 1), Vector3(0, top, 0.0055))
	# the name on a banner in the blind's colour
	var bc := Color(0.2, 0.3, 0.6)
	var c = b.get("colour")
	if c is Array and (c as Array).size() >= 3:
		bc = Color(float(c[0]), float(c[1]), float(c[2]))
	if done:
		bc = bc.darkened(0.5)
	_box(Vector3(COL_W - 0.012, 0.03, 0.002), Vector3(0, top - 0.032, 0.004), _mat(bc, 0.7, 0.3), col)
	_label(col, str(b.get("name", "")), 46, Color(1, 1, 1) if not done else Color(0.75, 0.75, 0.75), Vector3(0, top - 0.032, 0.0055))
	# the blind's chip
	var y := top - 0.08
	_chip(col, b.get("sprite"), Vector3(0, y, 0.005), 0.058, bc.lightened(0.2))
	y -= 0.04
	# the boss rule
	var desc := str(b.get("desc", ""))
	if desc != "":
		var d := _label(col, desc, 32, Color(1, 1, 1, 0.9), Vector3(0, y, 0.004), COL_W - 0.012)
		d.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		y -= 0.012 + 0.0165 * ceilf(desc.length() / 20.0) # (about 20 letters fit in a line)
	# the score it needs and the reward
	_label(col, "Score at least", 32, Color(1, 1, 1, 0.9) if not done else grey, Vector3(0, y, 0.004))
	_label(col, str(b.get("chips_text", "")), 64, RED if not done else grey, Vector3(0, y - 0.024, 0.004))
	var dollars := int(b.get("dollars", 0))
	_label(col, ("Reward: " + "$".repeat(dollars) + "+") if dollars > 0 else "No reward", 36, GOLD if not done else grey, Vector3(0, y - 0.05, 0.004))
	y -= 0.078
	# the tag for skipping it (Small and Big Blind, while it can still be skipped)
	var tag = b.get("tag")
	if tag is Dictionary and not done:
		_label(col, "or skip for", 30, Color(1, 1, 1, 0.7), Vector3(0, y, 0.004))
		y -= 0.026
		_chip(col, tag.get("sprite"), Vector3(-COL_W * 0.5 + 0.024, y, 0.005), 0.032, Color(0.55, 0.55, 0.6))
		var tn := _label(col, str(tag.get("name", "")), 38, Color(1, 1, 1), Vector3(-COL_W * 0.5 + 0.046, y, 0.004))
		tn.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		y -= 0.022
		var tdesc := str(tag.get("desc", "")).replace("\n", " ")
		if tdesc != "":
			var td := _label(col, tdesc, 30, Color(1, 1, 1, 0.85), Vector3(0, y, 0.004), COL_W - 0.012)
			td.vertical_alignment = VERTICAL_ALIGNMENT_TOP


## A blind's chip / a tag: its picture from the game, over a disc in its colour (seen until the
## atlas has arrived).
func _chip(parent: Node3D, sprite, pos: Vector3, size: float, colour: Color) -> void:
	var face := Node3D.new()
	face.position = pos
	parent.add_child(face)
	_faces.append([face, sprite, Vector2.ONE * size])
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = size * 0.42
	cyl.bottom_radius = size * 0.42
	cyl.height = 0.003
	disc.mesh = cyl
	disc.rotation_degrees.x = 90.0
	disc.position = pos - Vector3(0, 0, 0.002)
	disc.material_override = _mat(colour, 0.6, 0.3)
	parent.add_child(disc)


func _label(parent: Node3D, text: String, size: int, colour: Color, pos: Vector3, wrap := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = TEXT
	l.outline_size = 6
	l.outline_modulate = Color(0, 0, 0, 0.6)
	l.modulate = colour
	l.position = pos
	if wrap > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.width = wrap / TEXT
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
	if glow > 0.0: # (readable in the dark casino too)
		m.emission_enabled = true
		m.emission = colour
		m.emission_energy_multiplier = glow
	return m
