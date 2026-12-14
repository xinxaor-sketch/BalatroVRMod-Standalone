extends Node3D

#How it move (in meter)
@export var amplitude: float = 0.02
@export var speed: float = 1.0
@export var axis_amplitude: Vector3 = Vector3(1.0, 1.0, 1.0)
@export var axis_speed: Vector3 = Vector3(1.0, 1.3, 0.8)

#Every ball is different in speed
@export_range(0.0, 1.0, 0.01) var speed_variation: float = 0.25

var initial_position: Vector3
var phase: Vector3
var random_speed: Vector3


func _ready() -> void:
	initial_position = position

	#no synchro in space...
	phase = Vector3(
		randf_range(0.0, TAU),
		randf_range(0.0, TAU),
		randf_range(0.0, TAU)
	)

	# ... and speed.
	random_speed = Vector3(
		randf_range(1.0 - speed_variation, 1.0 + speed_variation),
		randf_range(1.0 - speed_variation, 1.0 + speed_variation),
		randf_range(1.0 - speed_variation, 1.0 + speed_variation)
	)


func _process(_delta: float) -> void:
	var t: float = Time.get_ticks_msec() / 1000.0

	position = initial_position + Vector3(
		sin(t * speed * axis_speed.x * random_speed.x + phase.x) * amplitude * axis_amplitude.x,
		sin(t * speed * axis_speed.y * random_speed.y + phase.y) * amplitude * axis_amplitude.y,
		sin(t * speed * axis_speed.z * random_speed.z + phase.z) * amplitude * axis_amplitude.z
	)
