extends Node

# A late physics callback keeps camera, parallax and HUD on the same pose.
signal present

func _ready() -> void:
	process_physics_priority = FrameSnapshot.Phase.VIEW
	process_mode = PROCESS_MODE_PAUSABLE

func _physics_process(_delta: float) -> void:
	present.emit()
