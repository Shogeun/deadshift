extends Node2D

const UI := preload("res://scripts/stage_ui.gd")
const ART := preload("res://assets/duel_revolver.png")
const REST := [Vector2(302, 304), Vector2(818, 304)]
const WIDTH := 256.0
const MUZZLE_ART_UV := Vector2(0.985, 0.19)
const CYLINDER_ART_UV := Vector2(0.40, 0.26)
const SHOT_EFFECT_SECONDS := 0.32
const BREAK_SECONDS := 0.62
const HIT_SECONDS := 0.106
# Irregular seams cut the same artwork into four matching pieces.
const BREAK_EDGES := [
	[Vector2(0, 0), Vector2(0, 1)],
	[Vector2(0.31, 0), Vector2(0.29, 0.34), Vector2(0.23, 0.49), Vector2(0.25, 1)],
	[Vector2(0.54, 0), Vector2(0.57, 0.18), Vector2(0.50, 0.33), Vector2(0.53, 1)],
	[Vector2(0.76, 0), Vector2(0.73, 0.16), Vector2(0.81, 0.36), Vector2(0.77, 1)],
	[Vector2(1, 0), Vector2(1, 1)],
]
const FLY_OUT := [Vector2(114, -22), Vector2(88, -108), Vector2(46, -76), Vector2(12, -135)]
const SPIN := [84.0, -86.0, 54.0, -115.0]

var props: Array[Sprite2D] = []
var loading_live_rounds: Array[Node2D] = []
var loading_dud_rounds: Array[Node2D] = []
var motion: Tween
var effect_progress := 1.0
var origin := Vector2.ZERO
var impact := Vector2.ZERO
var fragments: Array[Polygon2D] = []
var fragment_starts: Array[Vector2] = []
var fragment_angle := 0.0

func _ready() -> void:
	for player in range(2):
		var prop := Sprite2D.new()
		prop.texture = ART
		prop.flip_h = player == 1
		prop.scale = Vector2.ONE * (WIDTH / float(ART.get_width()))
		add_child(prop)
		props.append(prop)
	for player in range(props.size()):
		loading_live_rounds.append(UI.make_round_token(self))
		loading_dud_rounds.append(UI.make_dud_token(self))
	reset_props()

func set_actor(actor: int) -> void:
	for player in range(props.size()):
		props[player].modulate = Color.WHITE if player == actor else Color(0.67, 0.60, 0.55)

func reset_props() -> void:
	clear_fragments()
	for player in range(props.size()):
		props[player].show()
		props[player].position = REST[player]
		props[player].rotation_degrees = 5.0 if player == 0 else -5.0
	effect_progress = 1.0
	queue_redraw()

func aim(player: int) -> void:
	if motion and motion.is_running():
		motion.kill()
	reset_props()
	set_actor(player)
	motion = create_tween()
	motion.tween_property(props[player], "rotation_degrees", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func art_point(player: int, uv: Vector2) -> Vector2:
	var prop := props[player]
	var art_offset := (uv - Vector2(0.5, 0.5)) * ART.get_size()
	if prop.flip_h:
		art_offset.x = -art_offset.x
	return prop.transform * art_offset

func show_loading_round(player: int, progress: float, live: bool) -> void:
	var direction := 1.0 if player == 0 else -1.0
	var token := loading_live_rounds[player] if live else loading_dud_rounds[player]
	var other := loading_dud_rounds[player] if live else loading_live_rounds[player]
	other.hide()
	var entry := art_point(player, CYLINDER_ART_UV)
	var start := entry + Vector2(-106.0 * direction, -62.0)
	var path := smoothstep(0.0, 0.9, progress)
	token.position = start.lerp(entry, path) + Vector2(0, -12.0 * sin(PI * path))
	token.scale = Vector2(direction * 1.07, 1.30) * lerpf(1.0, 0.24, smoothstep(0.68, 1.0, progress))
	token.rotation_degrees = lerpf(22.0 * direction, 0.0, path)
	token.modulate.a = 1.0 - smoothstep(0.76, 1.0, progress)
	token.visible = progress < 1.0

func play_outcome(player: int, fired: bool, panel: Panel) -> void:
	if motion and motion.is_running():
		motion.kill()
	var direction := 1.0 if player == 0 else -1.0
	var prop := props[player]
	motion = create_tween()
	if fired:
		origin = art_point(player, MUZZLE_ART_UV)
		impact = art_point(1 - player, MUZZLE_ART_UV)
		var other := props[1 - player]
		var panel_rest := panel.position
		effect_progress = 0.0
		queue_redraw()
		var rest_angle := 5.0 * direction
		var start_pos := prop.position
		var start_angle := prop.rotation_degrees
		motion.tween_method(func(progress: float):
			var seconds := progress * BREAK_SECONDS
			var kick := smoothstep(0.0, 0.034, seconds) * (1.0 - smoothstep(0.055, 0.27, seconds))
			var hit := smoothstep(0.09, 0.13, seconds) * (1.0 - smoothstep(0.15, 0.29, seconds))
			var rest_pos: Vector2 = REST[player]
			var recoil_return := clampf(seconds / 0.28, 0.0, 1.0)
			prop.position = start_pos.lerp(rest_pos, recoil_return) + Vector2(-26 * direction, 6) * kick
			prop.rotation_degrees = lerpf(start_angle, rest_angle, recoil_return) - 14 * direction * kick
			if seconds >= HIT_SECONDS and other.visible:
				break_prop(other)
			if seconds >= HIT_SECONDS:
				scatter_fragments(direction, (seconds - HIT_SECONDS) / (BREAK_SECONDS - HIT_SECONDS))
			panel.position = panel_rest + Vector2(9 * direction, 0) * hit
			effect_progress = clampf(seconds / SHOT_EFFECT_SECONDS, 0.0, 1.0)
			queue_redraw(), 0.0, 1.0, BREAK_SECONDS)
		motion.finished.connect(clear_fragments)
	else:
		motion.tween_property(prop, "rotation_degrees", -3 * direction, 0.05)
		motion.tween_property(prop, "rotation_degrees", 5 * direction, 0.13)

func break_prop(prop: Sprite2D) -> void:
	var texture_size := ART.get_size()
	var facing := Vector2(-1, 1) if prop.flip_h else Vector2.ONE
	fragment_angle = prop.rotation_degrees
	for index in range(BREAK_EDGES.size() - 1):
		var normalized: Array = BREAK_EDGES[index].duplicate()
		var right_side: Array = BREAK_EDGES[index + 1].duplicate()
		right_side.reverse()
		normalized.append_array(right_side)

		var pivot_uv := Vector2.ZERO
		for uv: Vector2 in normalized:
			pivot_uv += uv
		pivot_uv /= normalized.size()

		var points := PackedVector2Array()
		var texture_uvs := PackedVector2Array()
		for uv: Vector2 in normalized:
			points.append((uv - pivot_uv) * texture_size * prop.scale * facing)
			texture_uvs.append(uv * texture_size)
		var fragment := Polygon2D.new()
		fragment.texture = ART
		fragment.polygon = points
		fragment.uv = texture_uvs
		fragment.position = prop.transform * ((pivot_uv - Vector2(0.5, 0.5)) * texture_size * facing)
		fragment.rotation_degrees = fragment_angle
		add_child(fragment)
		fragments.append(fragment)
		fragment_starts.append(fragment.position)
	prop.hide()

func scatter_fragments(direction: float, progress: float) -> void:
	for index in range(fragments.size()):
		var drift: Vector2 = FLY_OUT[index] * Vector2(direction, 1.0)
		fragments[index].position = fragment_starts[index] + drift * progress + Vector2(0, 129.0 * progress * progress)
		fragments[index].rotation_degrees = fragment_angle + SPIN[index] * direction * progress
		fragments[index].modulate.a = 1.0 - smoothstep(0.53, 1.0, progress)

func clear_fragments() -> void:
	for fragment in fragments:
		fragment.hide()
		fragment.queue_free()
	fragments.clear()
	fragment_starts.clear()

func _draw() -> void:
	if effect_progress >= 1.0:
		return
	var travel := clampf(effect_progress / 0.33, 0.0, 1.0)
	if effect_progress < 0.36:
		var fade := 1.0 - effect_progress / 0.36
		var tail := origin.lerp(impact, maxf(0.0, travel - 0.45))
		var head := origin.lerp(impact, travel)
		draw_line(tail, head, Color(1.0, 0.54, 0.19, fade), 9.0, true)
		draw_line(tail, head, Color(1.0, 0.93, 0.60, fade), 2.5, true)
		draw_burst(origin, 42.0, fade)
	if effect_progress > 0.24:
		var hit := (effect_progress - 0.24) / 0.76
		for i in range(7):
			var ray := Vector2.from_angle(float(i) * TAU / 7.0 + 0.35)
			var point := impact + ray * lerpf(9.0, 58.0, hit)
			draw_line(point, point + ray * 16.0 * (1.0 - hit),
				Color(1.0, 0.70, 0.31, 1.0 - hit), 3.0, true)
		draw_burst(impact, lerpf(28.0, 42.0, hit), (1.0 - hit) * 0.7)

func draw_burst(center: Vector2, radius: float, opacity: float) -> void:
	var points := PackedVector2Array()
	for i in range(16):
		var length := radius if i % 2 == 0 else radius * 0.34
		points.append(center + Vector2.from_angle(float(i) * TAU / 16.0) * length)
	draw_colored_polygon(points, Color(1.0, 0.71, 0.26, opacity * 0.8))
	draw_circle(center, radius * 0.22, Color(1.0, 0.97, 0.76, opacity))
