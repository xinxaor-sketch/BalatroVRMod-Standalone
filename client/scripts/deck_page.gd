extends Node3D
## The deck page of the Run Info board (its third side button).
##
## One grid: a column per rank (Ace .. 2) under a header tile that gives the rank's total, a row per
## suit on a band of the suit's colour (the pill at its left gives the suit's total), and every card of
## the run drawn on its own - so that cards of the same value with different effects (Lucky, Mult,
## Glass, editions, seals ...) can be told apart. A rank that several cards share gets a wider column;
## when the cards no longer fit side by side they overlap a little (at most a third) and shrink if
## need be. The left column gives the base cards (aces / faces / numbered) and holds the Stone cards.
## Under "Remaining" the cards that are no longer in the draw pile are greyed out and the numbers count
## only the cards still to come; under "Full Deck" everything counts.
##
## Interactive: point at a card and it comes forward, enlarged, whole (whatever overlapped it), while
## its row and column light up; click a suit or a rank to keep only that suit / rank in the light (the
## rest dims), click it again to let go.
##
## Same frame as the board: origin = its middle, face = +Z. main.gd feeds it (set_data), routes the
## clicks (press) and the laser (hover) - the targets are the bodies made here.

const TAB_REMAINING_ID := 900010
const TAB_FULL_ID := 900011
const SUIT_FOCUS_ID := 900020         # + suit (0..3)
const RANK_FOCUS_ID := 900030         # + rank (0..12)
const CARD_ID_BASE := 930000          # + the card's number in the order they are drawn
const SUITS := ["Spades", "Hearts", "Clubs", "Diamonds"]   # the rows, top to bottom
const GLYPHS := {"Spades": "♠", "Hearts": "♥", "Clubs": "♣", "Diamonds": "♦"}
const GLYPH_COLOURS := {
	"Spades": Color(0.12, 0.12, 0.2), "Hearts": Color(1.0, 0.2, 0.2),
	"Clubs": Color(0.1, 0.45, 0.85), "Diamonds": Color(1.0, 0.6, 0.1),
}
const BANDS := {
	"Spades": Color(0.24, 0.15, 0.55), "Hearts": Color(0.74, 0.17, 0.13),
	"Clubs": Color(0.0, 0.44, 0.74), "Diamonds": Color(0.65, 0.41, 0.0),
}
const RANKS := ["A", "K", "Q", "J", "10", "9", "8", "7", "6", "5", "4", "3", "2"]
const RED := Color(0.996, 0.373, 0.333)
const RED_DIM := Color(0.5, 0.2, 0.18)
const GOLD := Color(1.0, 0.82, 0.3)
const PILL := Color(0.75, 0.78, 0.85)
const TILE := Color(0.72, 0.75, 0.82)
const TILE_FACE := Color(0.95, 0.96, 1.0)
const DARK_TEXT := Color(0.1, 0.12, 0.16)
const BADGE := Color(0.13, 0.17, 0.19)
# priorities of the see-through surfaces: below 0 = drawn before the cards, above = over them
const BEHIND := -10
const OVER := 20

# the grid
const GRID_X0 := -0.186               # left edge (the suit pills)
const LABEL_W := 0.036
const COL_W := 0.0325                 # one card slot when nothing is shared
const GRID_LEFT := GRID_X0 + LABEL_W
const GRID_W := 13.0 * COL_W
const HEADER_Y := 0.1135              # the rank tiles
const TILE_H := 0.033
const ROW_TOP := 0.092
const ROW_H := 0.0655
const CARD_W := 0.0335
const CARD_ASPECT := 71.0 / 95.0
const MAX_OVERLAP := 0.35             # how much of a card the next one may hide
const Z_CARD := 0.004                 # the first card of a row; each next one lies a little higher
const Z_STEP := 0.0005
const Z_LAYER := 0.00005              # between the layers of one card (7 at most: less than Z_STEP)
const Z_DIM := 0.02                   # the dimming veil: over every card of a row
const POP_SCALE := 1.3
const POP_LIFT := 0.035
# the left column (base cards, Stone cards)
const LEFT_X := -0.231
const STONES_Y := -0.03

var _info: Dictionary = {}
var _full := false                    # false: the "Remaining" tab
var _sig := ""
var _rendered_full := false
var _needs_art := false
var _art_tries := 0
var _last_render_ms := 0
var _focus_suit := -1
var _focus_rank := -1
var _hover := -1                      # the target id of the card under the laser (-1: none)
var _popped := -1                     # the card that is out front right now
var _enabled := false                 # the targets are live only while the page is shown
var _game_labels: Array = []          # the labels in the game's font (the suit signs keep the default one)
var _font_used: Font = null
var _fixed_shapes: Array = []         # collision shapes that stay (tabs, suit pills)
var _tab_boxes: Array = []
var _tab_labels: Array = []
var _name_label: Label3D
var _rule_label: Label3D
var _base_title: Label3D
var _base_counts: Array = []          # aces, faces, numbered
var _suit_counts: Array = []
var _suit_pills: Array = []           # MeshInstance3D per suit
var _bands: Array = []                # MeshInstance3D per suit
var _rank_tiles: Array = []           # MeshInstance3D per rank (rebuilt with the cards)
var _rank_counts: Array = []          # Label3D per rank (rebuilt with the tiles)
var _dynamic: Node3D                  # tiles and cards: rebuilt when the cards or the tab change
var _cards := {}                      # target id -> {face, base, row, col}
var _dims: Array = []                 # {row, col, node}: what dims when a suit / rank is chosen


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


## A darker (or lighter) copy of a colour, still fully opaque.
func _shade(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, 1.0)


func _paint(mi: MeshInstance3D, colour: Color) -> void:
	((mi as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = colour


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


func _row_y(i: int) -> float:
	return ROW_TOP - (i + 0.5) * ROW_H


# ---------------------------------------------------------------- the fixed parts

func _build() -> void:
	# the tabs
	for i in 2:
		var x := -0.2185 + i * 0.11
		_tab_boxes.append(_quad(Vector2(0.105, 0.03), Vector3(x, 0.158, 0.002), RED if i == 0 else RED_DIM))
		_tab_labels.append(_text("", 34, Color.WHITE, Vector3(x, 0.158, 0.004)))
		_target(TAB_REMAINING_ID + i, "deck_tab", Vector3(0.11, 0.034, 0.02), Vector3(x, 0.158, 0.004))
	# the deck's name and rule
	_name_label = _text("", 38, GOLD, Vector3(0.1, 0.168, 0.003))
	_rule_label = _text("", 22, Color(1, 1, 1, 0.9), Vector3(0.1, 0.145, 0.003), true, 0.30)
	# the suit rows: a band, a pill (sign on top, total underneath), each pill a button
	for i in 4:
		var suit: String = SUITS[i]
		var y := _row_y(i)
		_bands.append(_quad(Vector2(GRID_W + 0.004, ROW_H - 0.004),
				Vector3(GRID_LEFT + GRID_W * 0.5, y, 0.001), _shade(BANDS[suit], 0.6)))
		var px := GRID_X0 + (LABEL_W - 0.002) * 0.5
		_suit_pills.append(_quad(Vector2(LABEL_W - 0.004, ROW_H - 0.004), Vector3(px, y, 0.002), PILL))
		_text(GLYPHS[suit], 44, GLYPH_COLOURS[suit], Vector3(px, y + 0.0135, 0.0045), false)
		_quad(Vector2(LABEL_W - 0.01, 0.016), Vector3(px, y - 0.0165, 0.0035), BADGE)
		_suit_counts.append(_text("0", 30, Color.WHITE, Vector3(px, y - 0.0165, 0.005)))
		_target(SUIT_FOCUS_ID + i, "deck_tab", Vector3(LABEL_W, ROW_H - 0.004, 0.02), Vector3(px, y, 0.004))
	# the left column: base cards
	_base_title = _text("", 26, RED, Vector3(LEFT_X, 0.118, 0.003))
	var marks := ["A", "K", "#"]
	for i in 3:
		var y := 0.092 - i * 0.028
		_quad(Vector2(0.022, 0.022), Vector3(LEFT_X - 0.024, y, 0.002), PILL)
		_text(marks[i], 30, DARK_TEXT, Vector3(LEFT_X - 0.024, y, 0.004))
		_base_counts.append(_text("0", 36, Color.WHITE, Vector3(LEFT_X + 0.016, y, 0.003)))
	_dynamic = Node3D.new()
	_dynamic.name = "DeckCards"
	add_child(_dynamic)
	_apply_font(true)
	_refresh_texts()
	_apply_highlights()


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
	_paint(_tab_boxes[0], RED_DIM if _full else RED)
	_paint(_tab_boxes[1], RED if _full else RED_DIM)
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


## A click on a tab, a suit pill or a rank tile (target id); false = not ours.
func press(id: int) -> bool:
	if id == TAB_REMAINING_ID or id == TAB_FULL_ID:
		var full := id == TAB_FULL_ID
		if full != _full:
			_full = full
			_render()
		return true
	if id >= SUIT_FOCUS_ID and id < SUIT_FOCUS_ID + 4:
		_focus_suit = -1 if _focus_suit == id - SUIT_FOCUS_ID else id - SUIT_FOCUS_ID
		_apply_focus()
		return true
	if id >= RANK_FOCUS_ID and id < RANK_FOCUS_ID + 13:
		_focus_rank = -1 if _focus_rank == id - RANK_FOCUS_ID else id - RANK_FOCUS_ID
		_apply_focus()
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


## The cards of the same value in a cell: the ones still to come first, then by enhancement and edition,
## so that equal cards sit side by side.
func _card_order(a: Dictionary, b: Dictionary) -> bool:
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
	_dims.clear()
	_rank_tiles.clear()
	_rank_counts.clear()
	_hover = -1
	_popped = -1
	_game_labels = _game_labels.filter(func(l): return is_instance_valid(l))
	var grid := []
	for i in 4:
		var row := []
		for j in 13:
			row.append([])
		grid.append(row)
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
		grid[si][14 - rank].append(c)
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
	# the width of each rank's column: as many card slots as the most numerous suit has cards of it
	var slots := []
	var total := 0
	for j in 13:
		var most := 1
		for i in 4:
			(grid[i][j] as Array).sort_custom(_card_order)
			most = maxi(most, (grid[i][j] as Array).size())
		slots.append(most)
		total += most
	var pitch := GRID_W / float(total)                 # from one slot to the next
	var cw := minf(CARD_W, pitch / (1.0 - MAX_OVERLAP)) # the cards shrink when the overlap would pass the limit
	var ch := cw / CARD_ASPECT
	_needs_art = false
	var next_id := CARD_ID_BASE
	var col_left := GRID_LEFT
	var lefts := []
	for j in 13:
		lefts.append(col_left)
		var width: float = int(slots[j]) * pitch
		var cx := col_left + width * 0.5
		# the header tile of the rank, a button
		var tile := _quad(Vector2(width - 0.003, TILE_H), Vector3(cx, HEADER_Y, 0.002),
				TILE_FACE if j >= 1 and j <= 3 else TILE, _dynamic)
		_rank_tiles.append(tile)
		_text(RANKS[j], 40, DARK_TEXT, Vector3(cx, HEADER_Y + 0.0078, 0.0045), true, 0.0, _dynamic)
		_quad(Vector2(minf(width - 0.009, 0.026), 0.014), Vector3(cx, HEADER_Y - 0.0105, 0.0035), BADGE, _dynamic)
		_rank_counts.append(_text(str(rank_n[j]), 28, Color.WHITE, Vector3(cx, HEADER_Y - 0.0105, 0.005), true, 0.0, _dynamic))
		_target(RANK_FOCUS_ID + j, "deck_tab", Vector3(width, TILE_H, 0.02), Vector3(cx, HEADER_Y, 0.004), _dynamic, false)
		col_left += width
	for i in 4:
		var y := _row_y(i)
		var z := Z_CARD
		for j in 13:
			var list: Array = grid[i][j]
			var width: float = int(slots[j]) * pitch
			# the veil that dims this cell when another suit / rank is chosen
			var dim := _quad(Vector2(width, ROW_H - 0.004), Vector3(float(lefts[j]) + width * 0.5, y, Z_DIM),
					Color(0, 0, 0, 0.62), _dynamic, OVER)
			dim.visible = false
			_dims.append({"row": i, "col": j, "node": dim})
			for k in list.size():
				var cx := float(lefts[j]) + k * pitch + cw * 0.5
				_make_card(list[k], next_id, Vector3(cx, y, z), cw, ch, pitch, i, j)
				next_id += 1
				z += Z_STEP
	# the Stone cards (neither suit nor rank): side by side in the left column
	if not stones.is_empty():
		stones.sort_custom(_card_order)
		var n := stones.size()
		var avail := 0.075 - cw
		var sp := 0.0
		if n > 1:
			sp = minf(cw * (1.0 - MAX_OVERLAP), avail / float(n - 1))
		var z := Z_CARD
		for k in n:
			_make_card(stones[k], next_id, Vector3(LEFT_X - 0.0375 + cw * 0.5 + k * sp, STONES_Y, z), cw, ch,
					cw if n == 1 else maxf(sp, 0.012), 4, 0)
			next_id += 1
			z += Z_STEP
		var stone_dim := _quad(Vector2(0.08, ch + 0.008), Vector3(LEFT_X, STONES_Y, Z_DIM), Color(0, 0, 0, 0.62), _dynamic, OVER)
		stone_dim.visible = false
		_dims.append({"row": 4, "col": -1, "node": stone_dim})
	# the pictures still on their way: drawn again a little later, a few times at most
	_last_render_ms = Time.get_ticks_msec()
	if _needs_art:
		_art_tries += 1
		if _art_tries > 20:
			_needs_art = false
	else:
		_art_tries = 0
	_apply_font(true)
	_apply_focus()
	_update_hover()


## One card, drawn whole on its own spot, with a target on the strip of it that shows.
func _make_card(item: Dictionary, id: int, pos: Vector3, cw: float, ch: float, strip: float, row: int, col: int) -> void:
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
	_cards[id] = {"face": face, "base": pos, "row": row, "col": col}


## Keep only a suit / a rank in the light (the cells outside dim), or everything when none is chosen.
func _apply_focus() -> void:
	for d in _dims:
		var node = d["node"]
		if node == null:
			continue
		var row := int(d["row"])
		var col := int(d["col"])
		var off := false
		if row == 4: # (Stone cards have neither suit nor rank)
			off = _focus_suit >= 0 or _focus_rank >= 0
		else:
			if _focus_suit >= 0 and row != _focus_suit:
				off = true
			if _focus_rank >= 0 and col != _focus_rank:
				off = true
		(node as MeshInstance3D).visible = off
	_apply_highlights()


## Tiles, pills and bands light up for the pointed card and for the chosen suit / rank.
func _apply_highlights() -> void:
	var hrow := -1
	var hcol := -1
	if _cards.has(_hover):
		hrow = int(_cards[_hover]["row"])
		hcol = int(_cards[_hover]["col"])
	for j in _rank_tiles.size():
		var lit: bool = j == hcol or j == _focus_rank
		_paint(_rank_tiles[j], GOLD if lit else (TILE_FACE if j >= 1 and j <= 3 else TILE))
	for i in _suit_pills.size():
		var lit: bool = i == hrow or i == _focus_suit
		_paint(_suit_pills[i], GOLD if lit else PILL)
		_paint(_bands[i], _shade(BANDS[SUITS[i]], 0.95 if lit else 0.6))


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
	_apply_highlights()
