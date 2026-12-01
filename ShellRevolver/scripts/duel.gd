extends CanvasLayer

signal restart_requested

enum Chamber { DUD, LIVE }

const UI := preload("res://scripts/stage_ui.gd")
const DUEL_PROPS := preload("res://scripts/duel_props.gd")
const CAPACITY := 6
const LIVE_CHANCE := 0.80
const DUD_CHANCE := 0.20
const SHOT_PAUSE := 0.35
const LIGHT_FADE := 0.14
const LOAD_TRAVEL_SECONDS := 0.44
const LOAD_BEAT_SECONDS := 0.09
const STANDBY := Color(0.72, 0.68, 0.65)
const SHADOW := Color(0.34, 0.29, 0.27)
const ACCENTS := [UI.GOLD, Color("d8b0a0")]

var chambers: Array[Array] = [[], []]
var spent: Array[int] = [0, 0]
var loaded: Array[int] = [0, 0]
var turn := 0
var finished := false
var winner := -1
var turn_label: Label
var result_label: Label
var hint_label: Label
var player_labels: Array[Label] = []
var chamber_markers: Array[Array] = []
var restart_button: Button
var player_panels: Array[Panel] = []
var prop_stage: Node2D
var curtain: ColorRect
var spotlight: TextureRect
var flash: ColorRect
var loading_tween: Tween
var loading := false
var intro_live: Array[int] = [0, 0]
var shot_pending := false
var shot_tween: Tween
var light_tween: Tween

func setup(live_counts: Array[int]) -> void:
	for player in range(chambers.size()):
		var magazine: Array = chambers[player]
		magazine.resize(CAPACITY)
		magazine.fill(Chamber.DUD)
		intro_live[player] = clampi(live_counts[player], 0, CAPACITY)
		for slot in range(intro_live[player]):
			magazine[slot] = Chamber.LIVE
		magazine.shuffle()
		loaded[player] = CAPACITY
	turn = randi_range(0, 1)

func _ready() -> void:
	var screen := ColorRect.new()
	screen.color = UI.BACK
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UI.glow(screen, Rect2(0, 100, 1120, 610), 0)
	curtain = add_light_layer(screen, Color(0.04, 0.014, 0.019, 0.0))
	spotlight = add_spotlight(screen)
	UI.sign(add_label(screen, "REVOLVER DUEL", Rect2(64, 30, 992, 47), 26, UI.IVORY, HORIZONTAL_ALIGNMENT_LEFT))
	UI.rule(screen, Vector2(64, 107), 992)
	turn_label = add_label(screen, "", Rect2(64, 144, 992, 70), 47, UI.IVORY)
	UI.emphasize(turn_label)
	result_label = add_label(screen, "", Rect2(64, 220, 992, 38), 22, UI.MUTED)
	prop_stage = DUEL_PROPS.new()
	screen.add_child(prop_stage)
	for player in range(chambers.size()):
		create_player_panel(screen, player)
	hint_label = add_label(screen, "PRESS SPACE TO FIRE", Rect2(64, 603, 992, 46), 23, UI.GOLD)
	restart_button = UI.button(screen, "PLAY AGAIN", Rect2(429, 599, 262, 54),
		restart_requested.emit, true)
	restart_button.hide()
	flash = add_light_layer(screen, Color(1.0, 0.73, 0.39, 0.0))
	render_turn("")

func begin_loading() -> void:
	if loading or loading_tween != null:
		return
	loading = true
	turn_label.text = "Loading the cylinders"
	turn_label.modulate = UI.GOLD
	result_label.text = "Gold: live rounds   /   Cross-marked: duds"
	hint_label.hide()
	for panel in player_panels:
		panel.modulate = Color.WHITE
	for prop in prop_stage.props:
		prop.modulate = Color.WHITE
	update_loading_display(0)
	# The animation shows counts, independent of the hidden randomized order.
	loading_tween = create_tween()
	loading_tween.tween_interval(0.26)
	for slot in range(CAPACITY):
		loading_tween.tween_callback(show_loading_labels.bind(slot))
		loading_tween.tween_method(show_loading_step.bind(slot), 0.0, 1.0, LOAD_TRAVEL_SECONDS)
		loading_tween.tween_callback(complete_loading_step.bind(slot + 1))
		loading_tween.tween_interval(LOAD_BEAT_SECONDS)
	loading_tween.tween_interval(0.18)
	loading_tween.finished.connect(func():
		loading = false
		render_turn("")
	)

func show_loading_labels(slot: int) -> void:
	for player in range(intro_live.size()):
		var live := slot < intro_live[player]
		var type_caption := "LIVE ROUND" if live else "DUD"
		player_labels[player].text = "LOADING %s   ·   %d / %d" % [type_caption, slot + 1, CAPACITY]
		player_labels[player].modulate = UI.GOLD if live else Color("f1b3a6")

func show_loading_step(progress: float, slot: int) -> void:
	for player in range(intro_live.size()):
		prop_stage.show_loading_round(player, progress, slot < intro_live[player])

func complete_loading_step(count: int) -> void:
	GameAudio.play("tap")
	update_loading_display(count)

func update_loading_display(count: int) -> void:
	for player in range(intro_live.size()):
		player_labels[player].modulate = UI.MUTED
		player_labels[player].text = "LIVE %d / %d   ·   LOADED %d / %d" % [
			mini(count, intro_live[player]), intro_live[player], count, CAPACITY
		]
		for slot in range(CAPACITY):
			var marker: Panel = chamber_markers[player][slot]
			var filled := slot < count
			marker.add_theme_stylebox_override("panel", UI.plate(
				Color("654a35") if filled else UI.BACK, ACCENTS[player] if filled else UI.RULE, 24))

func add_light_layer(screen: Control, tint: Color) -> ColorRect:
	var layer := ColorRect.new()
	layer.color = tint
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return layer

func add_spotlight(screen: Control) -> TextureRect:
	var falloff := Gradient.new()
	falloff.colors = PackedColorArray([Color(0.9, 0.55, 0.29, 0.32), Color(0.9, 0.55, 0.29, 0.0)])
	var light := GradientTexture2D.new()
	light.gradient = falloff
	light.fill = GradientTexture2D.FILL_RADIAL
	light.fill_from = Vector2(0.5, 0.5)
	light.fill_to = Vector2(1.0, 0.5)
	var pool := TextureRect.new()
	pool.texture = light
	pool.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pool.position.y = 234
	pool.size = Vector2(635, 366)
	pool.modulate.a = 0.0
	pool.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(pool)
	return pool

func spotlight_x(player: int) -> float:
	return player_panels[player].position.x + (player_panels[player].size.x - spotlight.size.x) * 0.5

func create_player_panel(screen: Control, player: int) -> void:
	var panel := Panel.new()
	panel.position = Vector2(64 + 516 * player, 383)
	panel.size = Vector2(476, 183)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UI.plate(UI.INK, UI.RULE))
	screen.add_child(panel)
	player_panels.append(panel)
	add_label(panel, "PLAYER %d" % (player + 1), Rect2(24, 22, 428, 31), 22, ACCENTS[player], HORIZONTAL_ALIGNMENT_LEFT)
	player_labels.append(add_label(panel, "", Rect2(24, 55, 428, 28), 18, UI.MUTED, HORIZONTAL_ALIGNMENT_LEFT))
	UI.rule(panel, Vector2(24, 97), 428)
	var markers: Array[Panel] = []
	for slot in range(CAPACITY):
		var marker := Panel.new()
		marker.position = Vector2(43 + 68 * slot, 112)
		marker.size = Vector2(48, 48)
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(marker)
		markers.append(marker)
	chamber_markers.append(markers)

func add_label(parent: Control, caption: String, bounds: Rect2, size: int, color: Color,
		alignment := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	return UI.label(parent, caption, bounds, size, color, alignment, VERTICAL_ALIGNMENT_CENTER)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		stage_shot()

func stage_shot() -> void:
	if loading or finished or shot_pending:
		return
	shot_pending = true
	if light_tween and light_tween.is_running():
		light_tween.kill()
	GameAudio.play("tap")
	prop_stage.aim(turn)
	hint_label.hide()
	result_label.text = ""
	spotlight.position.x = spotlight_x(turn)
	shot_tween = create_tween().set_parallel()
	shot_tween.tween_property(spotlight, "modulate:a", 1.0, LIGHT_FADE)
	shot_tween.tween_property(player_panels[turn], "modulate", Color.WHITE, LIGHT_FADE)
	shot_tween.tween_property(curtain, "color:a", 0.65, LIGHT_FADE)
	shot_tween.tween_property(player_panels[1 - turn], "modulate", SHADOW, LIGHT_FADE)
	shot_tween.tween_property(turn_label, "modulate:a", 0.70, LIGHT_FADE)
	shot_tween.chain().tween_interval(SHOT_PAUSE - LIGHT_FADE)
	shot_tween.finished.connect(reveal_shot)

func reveal_shot() -> void:
	var shooter := turn
	var incoming_light := player_panels[1 - shooter].modulate
	resolve_turn(randf())
	shot_pending = false
	prop_stage.play_outcome(shooter, finished and winner >= 0, player_panels[1 - shooter])

	light_tween = create_tween().set_parallel()
	light_tween.tween_property(curtain, "color:a", 0.0, 0.16)
	light_tween.tween_property(spotlight, "modulate:a", 0.0, 0.24)
	if finished and winner >= 0:
		flash.color.a = 0.16
		restart_button.hide()
		prop_stage.motion.finished.connect(restart_button.show, CONNECT_ONE_SHOT)
		turn_label.modulate.a = 0.0
		result_label.modulate.a = 0.0
		light_tween.tween_property(flash, "color:a", 0.0, 0.23)
		light_tween.tween_property(turn_label, "modulate:a", 1.0, 0.17).set_delay(0.10)
		light_tween.tween_property(result_label, "modulate:a", 1.0, 0.17).set_delay(0.10)
	elif not finished and turn != shooter:
		light_tween.tween_property(spotlight, "position:x", spotlight_x(turn), 0.16)
		player_panels[turn].modulate = incoming_light
		light_tween.tween_property(player_panels[turn], "modulate", Color.WHITE, 0.16)

func resolve_turn(roll: float) -> void:
	if finished:
		return
	var chamber: int = chambers[turn][spent[turn]]
	spent[turn] += 1
	loaded[turn] -= 1
	var chance := LIVE_CHANCE if chamber == Chamber.LIVE else DUD_CHANCE
	var cartridge := "Live round" if chamber == Chamber.LIVE else "Dud"
	if roll < chance:
		GameAudio.play("strike")
		winner = turn
		finished = true
		render_turn("Player %d · %s fired" % [turn + 1, cartridge])
		return
	var message := "Player %d · %s misfired" % [turn + 1, cartridge]

	GameAudio.play("misfire")
	if spent[0] == CAPACITY and spent[1] == CAPACITY:
		finished = true
		render_turn(message + " · Both cylinders spent")
		return
	var opponent := 1 - turn
	if spent[opponent] < CAPACITY:
		turn = opponent
	render_turn(message)

func render_turn(message: String) -> void:
	prop_stage.set_actor(winner if finished else turn)
	for player in range(chambers.size()):
		var lit := player == (winner if finished else turn)
		player_panels[player].modulate = Color.WHITE if lit else STANDBY
		player_panels[player].add_theme_stylebox_override("panel", UI.plate(UI.INK, ACCENTS[player] if lit else UI.RULE))
		player_labels[player].modulate = UI.MUTED
		player_labels[player].text = "ROUNDS LEFT  %d" % loaded[player]
		for slot in range(CAPACITY):
			var marker: Panel = chamber_markers[player][slot]
			var used := slot < spent[player]
			var active := not finished and player == turn and slot == spent[player]
			var fill: Color = UI.BACK if used else (ACCENTS[player] if active else Color("3b2529"))
			var border: Color = Color("4c3734") if used else (ACCENTS[player] if active else UI.RULE)
			marker.add_theme_stylebox_override("panel", UI.plate(fill, border, 24))
	result_label.text = message
	if finished:
		turn_label.modulate = UI.GOLD if winner >= 0 else UI.IVORY
		UI.sign(turn_label, 4)
		turn_label.add_theme_font_size_override("font_size", 58)
		turn_label.text = "Player %d wins" % (winner + 1) if winner >= 0 else "Draw"
		hint_label.hide()
		restart_button.show()
	else:
		turn_label.text = "Player %d's turn" % (turn + 1)
		turn_label.modulate = ACCENTS[turn]
		hint_label.show()
