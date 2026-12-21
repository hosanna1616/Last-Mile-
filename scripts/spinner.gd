class_name Spinner
extends Node3D
## Rotates its node around a local axis (water wheel, fans, radar...).

@export var axis := Vector3.FORWARD
@export var rate := 0.8


func _process(delta: float) -> void:
	rotate_object_local(axis.normalized(), rate * delta)
