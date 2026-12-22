extends Node3D
## The deck at a glance, like the game's own tally screen: one coloured row per suit, one column per
## rank (Ace .. 2), the number of cards left in the draw pile in each cell, the totals of each rank on
## its header tile and of each suit at the left. It floats above the deck while a hand is over it and
## turns to face you (main.gd places it and opens / closes it).

const RANKS := ["A", "K", "Q", "J", "10", "9", "8", "7", "6", "5", "4", "3", "2"]
const SUITS := ["Spades", "Hearts", "Clubs", "Diamonds"]          # the rows, top to bottom
const GLYPHS := {"Spades": "♠", "Hearts": "♥", "Clubs": "♣", "Diamonds": "♦"}
const ROW_COLOURS := {
	"Spades": Color(0.24, 0.15, 0.55), "Hearts": Color(0.74, 0.17, 0.13),
	"Clubs": Color(0.0, 0.44, 0.74), "Diamonds": Color(0.65, 0.41, 0.0),
}
const GLYPH_COLOURS := {
	"Spades": Color(0.12, 0.12, 0.2), "Hearts": Color(1.0, 0.2, 0.2),
	"Clubs": Color(0.1, 0.45, 0.85), "Diamonds": Color(1.0, 0.6, 0.1),
}
const LEFT_W := 0.088                # the suit labels
const COL_W := 0.0295                # one rank
const PAD := 0.014
const TILE_H := 0.044                # the rank tiles of the header
const ROW_H := 0.024
const ROW_GAP := 0.004
const W := PAD * 2.0 + LEFT_W + 13.0 * COL_W
const H := PAD * 2.0 + TILE_H + 0.004 + 4.0 * ROW_H + 3.0 * ROW_GAP
const DIM := Color(1, 1, 1, 0.28)    # a zero
const LIT := Color(1, 1, 1, 1)

var _cells := []                     # [suit index][rank index] -> Label3D
var _rank_totals := []               # Label3D per rank (on the tile)
var _suit_totals := []               # Label3D per suit
var _game_font_labels := []          # the number labels (the suit signs keep the default font)
var _open := false
var _t := 0.0
var _sig := ""
var _font_used: Font = null


func _ready() -> void:
	visible = false
	_build()


func _quad(size: Vector2, pos: Vector3, colour: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = colour
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	return mi


func _text(text: String, font_size: int, colour: Color, pos: Vector3, game_font := true) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = font_size
	l.pixel_size = 0.0006
	l.modulate = colour
	l.position = pos
	add_child(l)
	if game_font:
		_game_font_labels.append(l)
	return l


func _build() -> void:
	# frame and dark back
	_quad(Vector2(W + 0.012, H + 0.012), Vector3(0, 0, 0), Color(0.68, 0.72, 0.82))
	_quad(Vector2(W, H), Vector3(0, 0, 0.0015), Color(0.1, 0.14, 0.15))
	var x0 := -W * 0.5 + PAD + LEFT_W                      # where the rank columns start
	var tile_y := H * 0.5 - PAD - TILE_H * 0.5
	for j in 13:
		var cx := x0 + (j + 0.5) * COL_W
		var face := j >= 1 and j <= 3                       # K Q J are lighter, like the game's
		_quad(Vector2(COL_W - 0.003, TILE_H), Vector3(cx, tile_y, 0.003),
				Color(0.95, 0.96, 1.0) if face else Color(0.72, 0.75, 0.82))
		_text(RANKS[j], 40, Color(0.1, 0.12, 0.16), Vector3(cx, tile_y + 0.008, 0.0045))
		_quad(Vector2(COL_W - 0.009, 0.017), Vector3(cx, tile_y - 0.0135, 0.0045), Color(0.22, 0.29, 0.31))
		_rank_totals.append(_text("0", 28, Color.WHITE, Vector3(cx, tile_y - 0.0135, 0.006)))
	var row_top := H * 0.5 - PAD - TILE_H - 0.004
	for i in 4:
		var suit: String = SUITS[i]
		var ry := row_top - ROW_H * 0.5 - i * (ROW_H + ROW_GAP)
		# the coloured bar
		_quad(Vector2(13.0 * COL_W, ROW_H), Vector3(x0 + 6.5 * COL_W, ry, 0.003), ROW_COLOURS[suit])
		# the suit label: a light pill with the sign and a dark one with the total
		var lx := -W * 0.5 + PAD + (LEFT_W - 0.004) * 0.5
		_quad(Vector2(LEFT_W - 0.006, ROW_H), Vector3(lx, ry, 0.003), Color(0.78, 0.8, 0.86))
		_text(GLYPHS[suit], 34, GLYPH_COLOURS[suit], Vector3(lx - 0.027, ry + 0.0005, 0.0045), false)
		_quad(Vector2(0.05, ROW_H * 0.8), Vector3(lx + 0.0145, ry, 0.0045), Color(0.22, 0.29, 0.31))
		_suit_totals.append(_text("0", 30, Color.WHITE, Vector3(lx + 0.0145, ry, 0.006)))
		var row := []
		for j in 13:
			row.append(_text("0", 30, DIM, Vector3(x0 + (j + 0.5) * COL_W, ry, 0.0045)))
		_cells.append(row)
	_apply_font()


func _apply_font() -> void:
	if GameFont.font == null or GameFont.font == _font_used:
		return
	_font_used = GameFont.font
	for l in _game_font_labels:
		(l as Label3D).font = GameFont.font


## grid: {"Spades": [Ace .. 2 counts], "Hearts": ..., "Clubs": ..., "Diamonds": ...} = the cards left in
## the draw pile (the mod's state deck.grid). Missing data shows zeros.
func set_grid(grid: Dictionary) -> void:
	var sig := JSON.stringify(grid)
	if sig == _sig:
		return
	_sig = sig
	var rank_sum := []
	rank_sum.resize(13)
	rank_sum.fill(0)
	for i in 4:
		var row = grid.get(SUITS[i], [])
		var suit_sum := 0
		for j in 13:
			var n := 0
			if row is Array and j < (row as Array).size():
				n = int(row[j])
			suit_sum += n
			rank_sum[j] = int(rank_sum[j]) + n
			var cell: Label3D = _cells[i][j]
			cell.text = str(n)
			cell.modulate = LIT if n > 0 else DIM
		(_suit_totals[i] as Label3D).text = str(suit_sum)
	for j in 13:
		(_rank_totals[j] as Label3D).text = str(int(rank_sum[j]))


func set_open(on: bool) -> void:
	_open = on
	if on:
		_apply_font() # (the game's font may have arrived since)


## Floats above `anchor` and faces `eye` (the player's head).
func follow(anchor: Vector3, eye: Vector3) -> void:
	global_position = anchor
	var to_eye := eye - anchor
	if to_eye.length() > 0.05:
		# the front (+Z) toward the eye; the scale (the opening animation) is kept
		global_basis = Basis.looking_at(-to_eye.normalized(), Vector3.UP).scaled(scale)


func _process(delta: float) -> void:
	_t = move_toward(_t, 1.0 if _open else 0.0, delta * 7.0)
	visible = _t > 0.001
	var e := smoothstep(0.0, 1.0, _t)
	scale = Vector3.ONE * lerpf(0.55, 1.0, e)
