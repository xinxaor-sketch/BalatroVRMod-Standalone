extends Node3D
## The deck page of the Run Info board (its third side button), laid out like the game's own deck view:
## on the left the deck (name, rule), the base cards and the suit totals; then a column with the number
## of cards of each rank; then one row per suit, its cards side by side from Ace to 2, overlapping as
## much as needed to fit. There are no rank columns, so a rank with many cards does not stretch the
## table. Under "Remaining" the cards that are no longer in the draw pile are greyed out and the numbers
## count only the cards still to come; under "Full Deck" everything counts.
##
## Point at a card and it comes forward, enlarged and whole. Only the two tabs can be clicked.
##
## Same frame as the board: origin = its middle, face = +Z. main.gd feeds it (set_data), routes the
## clicks (press) and the laser (hover) - the targets are the bodies made here.

const TAB_REMAINING_ID := 900010
const TAB_FULL_ID := 900011
const CARD_ID_BASE := 930000          # + the card's number in the order they are drawn
const SUITS := ["Spades", "Hearts", "Clubs", "Diamonds"]   # the rows, top to bottom
const GLYPHS := {"Spades": "♠", "Hearts": "♥", "Clubs": "♣", "Diamonds": "♦"}
const GLYPH_COLOURS := {
	"Spades": Color(0.12, 0.12, 0.2), "Hearts": Color(1.0, 0.2, 0.2),
	"Clubs": Color(0.1, 0.45, 0.85), "Diamonds": Color(1.0, 0.6, 0.1),
}
const RANKS := ["A", "K", "Q", "J", "10", "9", "8", "7", "6", "5", "4", "3", "2"]
const RED := Color(0.996, 0.373, 0.333)
const GOLD := Color(1.0, 0.82, 0.3)
const PILL := Color(0.75, 0.78, 0.85)
const DARK_TEXT := Color(0.1, 0.12, 0.16)
const PANEL := Color(0.1, 0.14, 0.16)

# the card area (right)
const CARDS_LEFT := -0.128
const CARDS_W := 0.4005
const ROW_TOP := 0.14
const ROW_H := 0.0775
const CARD_H := 0.072
const CARD_W := CARD_H * 71.0 / 95.0
const Z_CARD := 0.004                 # the first card of a row; each next one lies a little higher
const Z_STEP := 0.0005
const Z_LAYER := 0.00005              # between the layers of one card (7 at most: less than Z_STEP)
const POP_SCALE := 1.3
const POP_LIFT := 0.035
# the left panel and the rank column
const LEFT_X := -0.223
const LEFT_W := 0.095
const RANK_X := -0.152
const STONES_Y := -0.142
const TAB_Y := 0.157

var _info: Dictionary = {}
var _full := false                    # false: the "Remaining" tab
var _sig := ""
var _rendered_full := false
var _needs_art := false
var _art_tries := 0
var _last_render_ms := 0
var _hover := -1                      # the target id of the card under the laser (-1: none)
var _popped := -1                     # the card that is out front right now
var _enabled := false                 # the targets are live only while the page is shown
var _game_labels: Array = []          # the labels in the game's font (the suit signs keep the default one)
var _font_used: Font = null
var _fixed_shapes: Array = []         # collision shapes that stay (tabs, suit pills)
var _tab_labels: Array = []
var _tab_marker: Label3D
var _name_label: Label3D
var _rule_label: Label3D
var _base_title: Label3D
var _base_counts: Array = []          # aces, faces, numbered
var _suit_counts: Array = []
var _rank_counts: Array = []          # Label3D per rank, top to bottom
var _dynamic: Node3D                  # the cards: rebuilt when they or the tab change
var _cards := {}                      # target id -> {face, base}


func _ready() -> void:
	_build()


# ---------------------------------------------------------------- helpers

## A flat coloured rectangle. Opaque unless the colour is see-through; a see-through one is sorted with
## `priority` against the cards (the cards' own surfaces are see-through too: left to the default order,
## a veil behind them could be drawn over them).
func _quad(size: Vector2, pos: Vector3, colour: Color, parent: Node3D = null, priority := 0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = colour
	if colour.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.render_priority = priority
	mi.material_override = m
	mi.position = pos
	(parent if parent != null else self).add_child(mi)
	return mi


func _text(text: String, font_size: int, colour: Color, pos: Vector3, game_font := true, wrap := 0.0, parent: Node3D = null) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = font_size
	l.pixel_size = 0.0004
	l.modulate = colour
	l.position = pos
	if wrap > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.width = wrap / l.pixel_size
	(parent if parent != null else self).add_child(l)
	if game_font:
		_game_labels.append(l)
	return l


## A laser target: a box of this size at this place; `kind` "deck_tab" = clicked, "deck_cell" = pointed at.
func _target(id: int, kind: String, size: Vector3, pos: Vector3, parent: Node3D = null, fixed := true) -> void:
	var body := StaticBody3D.new()
	body.set_meta("target_id", id)
	body.set_meta("kind", kind)
	body.position = pos
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	shape.disabled = not _enabled
	body.add_child(shape)
	(parent if parent != null else self).add_child(body)
	if fixed:
		_fixed_shapes.append(shape)


# ---------------------------------------------------------------- the fixed parts

func _build() -> void:
	# the tabs, with a marker over the one shown
	for i in 2:
		var x := -0.058 + i * 0.116
		_quad(Vector2(0.11, 0.028), Vector3(x, TAB_Y, 0.002), RED)
		_tab_labels.append(_text("", 32, Color.WHITE, Vector3(x, TAB_Y, 0.004)))
		_target(TAB_REMAINING_ID + i, "deck_tab", Vector3(0.114, 0.032, 0.02), Vector3(x, TAB_Y, 0.004))
	_tab_marker = _text("▼", 30, RED, Vector3(-0.058, TAB_Y + 0.021, 0.004), false)
	# the backgrounds: deck box, base cards box, rank column, cards
	_quad(Vector2(LEFT_W, 0.084), Vector3(LEFT_X, 0.098, 0.001), PANEL)
	_quad(Vector2(LEFT_W, 0.165), Vector3(LEFT_X, -0.0315, 0.001), PANEL)
	_quad(Vector2(0.04, ROW_H * 4.0), Vector3(RANK_X, ROW_TOP - ROW_H * 2.0, 0.001), PANEL)
	_quad(Vector2(CARDS_W + 0.006, ROW_H * 4.0), Vector3(CARDS_LEFT + CARDS_W * 0.5, ROW_TOP - ROW_H * 2.0, 0.001), PANEL)
	# the deck's name, and its rule on a white box
	_name_label = _text("", 32, Color.WHITE, Vector3(LEFT_X, 0.128, 0.003))
	_quad(Vector2(LEFT_W - 0.01, 0.054), Vector3(LEFT_X, 0.086, 0.002), Color.WHITE)
	_rule_label = _text("", 20, DARK_TEXT, Vector3(LEFT_X, 0.086, 0.004), true, LEFT_W - 0.014)
	_rule_label.outline_size = 0
	# base cards: aces, faces, numbered
	_base_title = _text("", 24, RED, Vector3(LEFT_X, 0.04, 0.003))
	var marks := ["A", "K", "#"]
	for i in 3:
		var x := LEFT_X + (i - 1) * 0.029
		_quad(Vector2(0.021, 0.021), Vector3(x, 0.018, 0.002), PILL)
		_text(marks[i], 30, DARK_TEXT, Vector3(x, 0.018, 0.004))
		_base_counts.append(_text("0", 30, Color.WHITE, Vector3(x, -0.004, 0.003)))
	# suit totals, two by two
	for i in 4:
		var x := LEFT_X + (-0.018 if i % 2 == 0 else 0.018)
		var y := -0.033 if i < 2 else -0.078
		_quad(Vector2(0.023, 0.023), Vector3(x, y, 0.002), PILL)
		_text(GLYPHS[SUITS[i]], 40, GLYPH_COLOURS[SUITS[i]], Vector3(x, y, 0.004), false)
		_suit_counts.append(_text("0", 30, Color.WHITE, Vector3(x, y - 0.022, 0.003)))
	# the rank column
	var step := ROW_H * 4.0 / 13.0
	for j in 13:
		var y := ROW_TOP - (j + 0.5) * step
		_quad(Vector2(0.017, step - 0.004), Vector3(RANK_X - 0.009, y, 0.002), PILL)
		_text(RANKS[j], 26, DARK_TEXT, Vector3(RANK_X - 0.009, y, 0.004))
		_rank_counts.append(_text("0", 30, Color.WHITE, Vector3(RANK_X + 0.0095, y, 0.003)))
	_dynamic = Node3D.new()
	_dynamic.name = "DeckCards"
	add_child(_dynamic)
	_apply_font(true)
	_refresh_texts()


func _apply_font(force := false) -> void:
	if GameFont.font == null or (GameFont.font == _font_used and not force):
		return
	_font_used = GameFont.font
	for l in _game_labels:
		if is_instance_valid(l):
			(l as Label3D).font = GameFont.font


func _labels() -> Dictionary:
	var l = _info.get("labels", {})
	return l if l is Dictionary else {}


func _refresh_texts() -> void:
	var lab := _labels()
	(_tab_labels[0] as Label3D).text = str(lab.get("remaining", "Remaining"))
	(_tab_labels[1] as Label3D).text = str(lab.get("full", "Full Deck"))
	_tab_marker.position.x = 0.058 if _full else -0.058
	_name_label.text = str(_info.get("name", ""))
	_rule_label.text = str(_info.get("text", "")).replace("\n", " ")
	_base_title.text = str(lab.get("base", "Base Cards"))


# ---------------------------------------------------------------- data in, clicks and laser

## The page's data from the mod (state "deck_page": sig, cards, name, text, labels). {} = nothing yet.
func set_data(info: Dictionary) -> void:
	if _dynamic == null:
		return
	_apply_font()
	if info.is_empty():
		return
	var sig := str(info.get("sig", ""))
	if sig == _sig and _rendered_full == _full and (not _needs_art or Time.get_ticks_msec() - _last_render_ms < 500):
		return
	_info = info
	_sig = sig
	_render()


## The targets can be reached only while the page is shown (hidden nodes keep their collision bodies).
func set_tabs_enabled(on: bool) -> void:
	_enabled = on
	if not on:
		hover(-1)
	for sh in _fixed_shapes:
		if is_instance_valid(sh):
			(sh as CollisionShape3D).set_deferred("disabled", not on)
	if _dynamic != null:
		for sh in _dynamic.find_children("*", "CollisionShape3D", true, false):
			(sh as CollisionShape3D).set_deferred("disabled", not on)


## A click on a tab (target id); false = not ours.
func press(id: int) -> bool:
	if id == TAB_REMAINING_ID or id == TAB_FULL_ID:
		var full := id == TAB_FULL_ID
		if full != _full:
			_full = full
			_render()
		return true
	return false


## The laser rests on a card (target id) or on nothing / something else (-1).
func hover(id: int) -> void:
	var card_id := id if _cards.has(id) else -1
	if card_id == _hover:
		return
	_hover = card_id
	_update_hover()


# ---------------------------------------------------------------- drawing

func _render() -> void:
	_rendered_full = _full
	_refresh_texts()
	_render_cards()


## A row's order: Ace to 2; within a rank the cards still to come first, then equal cards side by side.
func _card_order(a: Dictionary, b: Dictionary) -> bool:
	var na := int(a.get("rank", 0))
	var nb := int(b.get("rank", 0))
	if na != nb:
		return na > nb
	var ra := bool(a.get("rem", false))
	var rb := bool(b.get("rem", false))
	if ra != rb:
		return ra
	var ka := str(a.get("key", "")) + "|" + str(a.get("ed", ""))
	var kb := str(b.get("key", "")) + "|" + str(b.get("ed", ""))
	return ka < kb


func _render_cards() -> void:
	for c in _dynamic.get_children():
		c.queue_free()
	_cards.clear()
	_hover = -1
	_popped = -1
	_game_labels = _game_labels.filter(func(l): return is_instance_valid(l))
	var rows := [[], [], [], []]
	var stones := []
	var base := [0, 0, 0]
	var suit_n := [0, 0, 0, 0]
	var rank_n := []
	rank_n.resize(13)
	rank_n.fill(0)
	var cards = _info.get("cards", [])
	if not (cards is Array):
		cards = []
	for c in cards:
		if not (c is Dictionary):
			continue
		var counted: bool = _full or bool(c.get("rem", false))
		if bool(c.get("stone", false)):
			stones.append(c)
			continue
		var si := SUITS.find(str(c.get("suit", "")))
		var rank := int(c.get("rank", 0))
		if si < 0 or rank < 2 or rank > 14:
			continue
		rows[si].append(c)
		if counted:
			suit_n[si] += 1
			rank_n[14 - rank] = int(rank_n[14 - rank]) + 1
			if rank == 14:
				base[0] += 1
			elif rank >= 11:
				base[1] += 1
			else:
				base[2] += 1
	for i in 3:
		(_base_counts[i] as Label3D).text = str(base[i])
	for i in 4:
		(_suit_counts[i] as Label3D).text = str(suit_n[i])
	for j in 13:
		(_rank_counts[j] as Label3D).text = str(rank_n[j])
	_needs_art = false
	var next_id := CARD_ID_BASE
	for i in 4:
		var list: Array = rows[i]
		list.sort_custom(_card_order)
		var n := list.size()
		# side by side when they fit, else overlapped so that the row is exactly full
		var pitch := CARD_W + 0.002
		if n > 1:
			pitch = minf(pitch, (CARDS_W - CARD_W) / float(n - 1))
		var left := CARDS_LEFT + (CARDS_W - (CARD_W + pitch * maxi(n - 1, 0))) * 0.5
		var y := ROW_TOP - (i + 0.5) * ROW_H
		for k in n:
			var strip := CARD_W if k == n - 1 else pitch
			_make_card(list[k], next_id, Vector3(left + CARD_W * 0.5 + k * pitch, y, Z_CARD + k * Z_STEP),
					CARD_W, CARD_H, strip)
			next_id += 1
	# the Stone cards (neither suit nor rank): under the suit totals
	if not stones.is_empty():
		stones.sort_custom(_card_order)
		var n := stones.size()
		var ch := 0.048
		var cw := ch * 71.0 / 95.0
		var sp := 0.0
		if n > 1:
			sp = minf(cw + 0.002, (LEFT_W - cw) / float(n - 1))
		var left := LEFT_X - (cw + sp * (n - 1)) * 0.5
		for k in n:
			_make_card(stones[k], next_id, Vector3(left + cw * 0.5 + k * sp, STONES_Y, Z_CARD + k * Z_STEP),
					cw, ch, cw if k == n - 1 else sp)
			next_id += 1
	# the pictures still on their way: drawn again a little later, a few times at most
	_last_render_ms = Time.get_ticks_msec()
	if _needs_art:
		_art_tries += 1
		if _art_tries > 20:
			_needs_art = false
	else:
		_art_tries = 0
	_apply_font(true)
	_update_hover()


## One card, drawn whole on its own spot, with a target on the strip of it that shows.
func _make_card(item: Dictionary, id: int, pos: Vector3, cw: float, ch: float, strip: float) -> void:
	var it: Dictionary = item.duplicate()
	it["gr"] = (not _full) and not bool(it.get("rem", false))
	var layers := CardArt.card_layers(it)
	if layers.is_empty():
		_needs_art = true # (the pictures may still be on their way: tried again with the next data)
	var face := Node3D.new()
	face.position = pos
	_dynamic.add_child(face)
	CardArt.apply_layers(face, layers, Vector2(cw, ch), 0.0, Z_LAYER, 7)
	_target(id, "deck_cell", Vector3(minf(strip, cw), ch, 0.02), Vector3(pos.x - cw * 0.5 + minf(strip, cw) * 0.5, pos.y, pos.z + 0.006), _dynamic, false)
	_cards[id] = {"face": face, "base": pos}


## The pointed card comes forward, enlarged and whole; the one before it goes back.
func _update_hover() -> void:
	if _popped >= 0 and _cards.has(_popped):
		var old: Dictionary = _cards[_popped]
		var f_old := old["face"] as Node3D
		if is_instance_valid(f_old):
			f_old.scale = Vector3.ONE
			f_old.position = old["base"]
	_popped = -1
	if _hover >= 0 and _cards.has(_hover):
		var cur: Dictionary = _cards[_hover]
		var f := cur["face"] as Node3D
		if is_instance_valid(f):
			f.scale = Vector3(POP_SCALE, POP_SCALE, 1.0)
			f.position = (cur["base"] as Vector3) + Vector3(0, 0, POP_LIFT)
		_popped = _hover
