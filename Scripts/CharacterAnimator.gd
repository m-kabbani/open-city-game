extends Node3D
class_name CharacterAnimator
## Lightweight procedural animator for the low-poly humanoid.
##
## No imported animation assets: idle / walk / run all emerge from swinging the
## limb pivots with an amplitude and frequency that scale with the player's
## speed. Driven each physics frame by Player.gd via animate(). This keeps the
## character asset-free (no copyright), tiny, and mobile-friendly.

@export var run_reference_speed: float = 8.0   ## Speed treated as a full run.
@export var walk_amplitude: float = 0.25       ## Limb swing (radians) at a walk.
@export var run_amplitude: float = 0.85        ## Limb swing (radians) at a run.
@export var walk_frequency: float = 6.0        ## Step rate at a walk.
@export var run_frequency: float = 12.0        ## Step rate at a run.
@export var blend_speed: float = 8.0           ## How fast gait blends in/out.

@onready var _hips: Node3D = $Hips
@onready var _shoulder_l: Node3D = $Hips/ShoulderL
@onready var _shoulder_r: Node3D = $Hips/ShoulderR
@onready var _hip_l: Node3D = $Hips/HipL
@onready var _hip_r: Node3D = $Hips/HipR

var _phase: float = 0.0
var _time: float = 0.0
var _amplitude: float = 0.0
var _frequency: float = 0.0
var _lean: float = 0.0
var _base_hips_y: float = 0.0


func _ready() -> void:
	_base_hips_y = _hips.position.y


## Called by Player.gd every physics frame with the current planar speed (m/s).
func animate(delta: float, speed: float) -> void:
	_time += delta
	var ratio := clampf(speed / run_reference_speed, 0.0, 1.0)
	var moving := speed > 0.2

	# Blend the gait parameters toward their targets for smooth transitions.
	var target_amp := lerpf(walk_amplitude, run_amplitude, ratio) if moving else 0.0
	var target_freq := lerpf(walk_frequency, run_frequency, ratio) if moving else 0.0
	var target_lean := lerpf(0.0, 0.14, ratio) if moving else 0.0
	var t := clampf(blend_speed * delta, 0.0, 1.0)
	_amplitude = lerpf(_amplitude, target_amp, t)
	_frequency = lerpf(_frequency, target_freq, t)
	_lean = lerpf(_lean, target_lean, t)

	_phase += _frequency * delta
	var swing := sin(_phase) * _amplitude
	var arm_swing := sin(_phase) * _amplitude * 0.8

	# Legs and arms swing in opposition (contralateral gait).
	_hip_l.rotation.x = swing
	_hip_r.rotation.x = -swing
	_shoulder_l.rotation.x = -arm_swing
	_shoulder_r.rotation.x = arm_swing

	# Vertical bob while moving, subtle breathing while idle.
	var bob := absf(sin(_phase)) * _amplitude * 0.06
	var breathe := sin(_time * 2.0) * 0.01 if not moving else 0.0
	_hips.position.y = _base_hips_y + bob + breathe

	# Slight forward lean at speed.
	_hips.rotation.x = _lean
