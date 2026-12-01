extends Node2D

const GLOVE := preload("res://assets/magician_glove.png")
const HAND_WIDTH := 176.0
const LEFT_REST := Vector2(152, 275)
const RIGHT_REST := Vector2(968, 275)

var left_hand: Sprite2D
var right_hand: Sprite2D
var idle_clock := 0.0
var shuffling := false

func _ready() -> void:
	left_hand = make_hand(false)
	right_hand = make_hand(true)
	rest()

func _process(delta: float) -> void:
	idle_clock += delta
	if not shuffling:
		rest()

func make_hand(mirror: bool) -> Sprite2D:
	var hand := Sprite2D.new()
	hand.texture = GLOVE
	hand.flip_h = mirror
	hand.scale = Vector2.ONE * (HAND_WIDTH / float(GLOVE.get_width()))
	add_child(hand)
	return hand

func idle_position(anchor: Vector2, beat: float) -> Vector2:
	return anchor + Vector2(sin(beat * 0.72) * 3.0, sin(beat) * 5.0)

func idle_angle(beat: float, side: float) -> float:
	return side * (8.0 + sin(beat + 0.5) * 3.2)

func rest() -> void:
	var left_beat := idle_clock * 2.9
	var right_beat := idle_clock * 2.4 + 1.7
	left_hand.position = idle_position(LEFT_REST, left_beat)
	right_hand.position = idle_position(RIGHT_REST, right_beat)
	left_hand.rotation_degrees = idle_angle(left_beat, 1.0)
	right_hand.rotation_degrees = idle_angle(right_beat, -1.0)

func pose(first_cup: Vector2, second_cup: Vector2, progress: float) -> void:
	shuffling = true
	rest()
	var reach := sin(progress * PI)
	var blend := smoothstep(0.0, 0.62, reach)
	# Step the wrist angle without changing the cup's motion or the return to rest.
	var stepped_reach := sin(floorf(progress * 5.0) * PI / 5.0)
	var side_offset := lerpf(120.0, 71.0, reach)
	var height := lerpf(117.0, 65.0, reach)
	var left_target := Vector2(first_cup.x - side_offset, maxf(first_cup.y - height, 243.0))
	var right_target := Vector2(second_cup.x + side_offset, maxf(second_cup.y - height, 243.0))
	var turn_angle := lerpf(27.0, 10.0, stepped_reach)
	left_hand.position = left_hand.position.lerp(left_target, blend)
	right_hand.position = right_hand.position.lerp(right_target, blend)
	left_hand.rotation_degrees = lerpf(left_hand.rotation_degrees, turn_angle, blend)
	right_hand.rotation_degrees = lerpf(right_hand.rotation_degrees, -turn_angle, blend)

func finish_shuffle() -> void:
	shuffling = false
	rest()
