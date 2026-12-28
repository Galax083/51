class_name ExpDamp
extends RefCounted

## Shared frame-rate-independent exponential damping helper:
##   alpha = 1.0 - exp(-lambda * delta)
## Ensures identical convergence across 30, 60, and 120 FPS.

const REF_FPS: float = 60.0


static func weight(lambda: float, delta: float) -> float:
	if delta <= 0.0 or lambda <= 0.0:
		return 0.0
	return 1.0 - exp(-lambda * delta)


static func lambda_from_frame_weight(frame_weight: float, ref_fps: float = REF_FPS) -> float:
	var w: float = clampf(frame_weight, 0.0, 0.999999)
	if w <= 0.0 or ref_fps <= 0.0:
		return 0.0
	return -ref_fps * log(1.0 - w)


static func damp_float(current: float, target: float, lambda: float, delta: float) -> float:
	return lerpf(current, target, weight(lambda, delta))


static func damp_vec2(current: Vector2, target: Vector2, lambda: float, delta: float) -> Vector2:
	return current.lerp(target, weight(lambda, delta))


static func damp_vec3(current: Vector3, target: Vector3, lambda: float, delta: float) -> Vector3:
	return current.lerp(target, weight(lambda, delta))


static func damp_angle(current: float, target: float, lambda: float, delta: float) -> float:
	return lerp_angle(current, target, weight(lambda, delta))
