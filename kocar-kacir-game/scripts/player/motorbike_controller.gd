class_name MotorbikeController
extends CharacterBody3D

@export var max_speed: float = 22.0
@export var reverse_speed: float = 8.0
@export var acceleration: float = 18.0
@export var brake_deceleration: float = 28.0
@export var coast_deceleration: float = 7.0
@export var turn_speed: float = 2.4
@export var gravity_accel: float = 20.0

@onready var visual_pivot: Node3D = $VisualPivot

var _forward_speed: float = 0.0


func _physics_process(delta: float) -> void:
	var throttle := Input.get_axis("move_backward", "move_forward")
	var steer := Input.get_axis("turn_right", "turn_left")
	var braking := Input.is_action_pressed("handbrake")
	apply_drive_input(throttle, steer, braking, delta)
	move_and_slide()
	_forward_speed = -transform.basis.z.dot(Vector3(velocity.x, 0.0, velocity.z))


func apply_drive_input(throttle: float, steer: float, braking: bool, delta: float) -> void:
	if braking:
		_forward_speed = move_toward(_forward_speed, 0.0, brake_deceleration * delta)
	elif throttle > 0.05:
		_forward_speed = move_toward(_forward_speed, max_speed * throttle, acceleration * delta)
	elif throttle < -0.05:
		var decel := brake_deceleration if _forward_speed > 0.5 else acceleration
		_forward_speed = move_toward(_forward_speed, reverse_speed * throttle, decel * delta)
	else:
		_forward_speed = move_toward(_forward_speed, 0.0, coast_deceleration * delta)

	var speed_factor := clampf(absf(_forward_speed) / 4.0, 0.25, 1.0)
	var dir_sign := -1.0 if _forward_speed < -0.5 else 1.0
	if absf(steer) > 0.01 and (absf(_forward_speed) > 0.2 or absf(throttle) > 0.05):
		rotate_y(steer * turn_speed * speed_factor * dir_sign * delta)

	if visual_pivot != null:
		var target_lean := -steer * 0.28 * clampf(absf(_forward_speed) / max_speed, 0.0, 1.0)
		visual_pivot.rotation.z = lerpf(visual_pivot.rotation.z, target_lean, minf(1.0, delta * 10.0))

	var forward_dir := -transform.basis.z
	forward_dir.y = 0.0
	forward_dir = forward_dir.normalized()

	var vel_y := velocity.y
	if not is_on_floor():
		vel_y -= gravity_accel * delta
	elif vel_y < 0.0:
		vel_y = 0.0

	velocity = Vector3(forward_dir.x * _forward_speed, vel_y, forward_dir.z * _forward_speed)


func get_forward_xz() -> Vector2:
	var fwd := -global_transform.basis.z
	var v := Vector2(fwd.x, fwd.z)
	if v.length_squared() < 1e-6:
		return Vector2(0.0, -1.0)
	return v.normalized()


func reset_pose(pos: Vector3, yaw_rad: float) -> void:
	global_position = pos
	rotation = Vector3(0.0, yaw_rad, 0.0)
	velocity = Vector3.ZERO
	_forward_speed = 0.0
