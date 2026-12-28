class_name StepAssistHelper
extends RefCounted

## Helper statico condiviso per lo step-assist dei CharacterBody3D (PlayerController, FighterActor).

const STEP_HEIGHT := 0.32


static func apply(body: CharacterBody3D, step_height: float = STEP_HEIGHT) -> void:
	if body == null or not body.is_on_floor():
		return
	var horiz: Vector3 = Vector3(body.velocity.x, 0.0, body.velocity.z)
	if horiz.length_squared() <= 0.04:
		return
	var step_probe: Vector3 = horiz.normalized() * 0.30
	if body.test_move(body.global_transform, step_probe):
		var lifted: Transform3D = body.global_transform
		lifted.origin.y += step_height
		if not body.test_move(lifted, step_probe):
			body.velocity.y = maxf(body.velocity.y, 4.6)
