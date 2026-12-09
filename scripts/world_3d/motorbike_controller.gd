class_name MotorbikeController
extends CharacterBody3D

@export var max_speed: float = 20.0
@export var reverse_speed: float = 7.0
@export var acceleration: float = 24.0
@export var deceleration: float = 20.0
@export var turn_speed: float = 2.4
@export var lean_angle_deg: float = 16.0

var _current_speed: float = 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)

@onready var visual_root: Node3D = $BikeVisual
@onready var camera_pivot: Node3D = $CameraPivot
@onready var main_camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var minimap_arrow: MeshInstance3D = $MinimapArrow


func _ready() -> void:
	if main_camera:
		main_camera.set_cull_mask_value(2, false)


func place_at(world_pos: Vector3, look_at_pos: Vector3) -> void:
	velocity = Vector3.ZERO
	_current_speed = 0.0
	global_position = world_pos + Vector3(0.0, 0.5, 0.0)
	var flat_dir := look_at_pos - world_pos
	flat_dir.y = 0.0
	if flat_dir.length_squared() > 0.001:
		rotation.y = atan2(-flat_dir.x, -flat_dir.z)


func _physics_process(delta: float) -> void:
	var throttle := Input.get_axis("move_backward", "move_forward")
	var steer := Input.get_axis("turn_right", "turn_left")

	if throttle > 0.0:
		_current_speed = move_toward(_current_speed, max_speed * throttle, acceleration * delta)
	elif throttle < 0.0:
		_current_speed = move_toward(_current_speed, reverse_speed * throttle, acceleration * delta)
	else:
		_current_speed = move_toward(_current_speed, 0.0, deceleration * delta)

	# Allow responsive steering while moving, plus gentle stationary pivot so WASD always feels alive
	var speed_factor := clampf(absf(_current_speed) / 4.0, 0.35, 1.0)
	var steer_dir := 1.0 if _current_speed >= -0.2 else -1.0
	rotate_y(steer * turn_speed * speed_factor * steer_dir * delta)

	if visual_root:
		var target_roll := -steer * deg_to_rad(lean_angle_deg) * clampf(absf(_current_speed) / max_speed, 0.0, 1.0)
		visual_root.rotation.z = lerpf(visual_root.rotation.z, target_roll, 10.0 * delta)

	var forward := -transform.basis.z
	velocity.x = forward.x * _current_speed
	velocity.z = forward.z * _current_speed

	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	move_and_slide()
