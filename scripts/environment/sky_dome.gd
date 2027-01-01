class_name SkyDome
extends MeshInstance3D

## Keeps the gradient sky centred on the camera. A fixed dome has to be large enough
## to enclose the whole street, and a large dome gets clipped by the camera's far
## plane (150 m on LOW), which is why LOW lost the gradient and went flat black.

func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		global_position = cam.global_position
