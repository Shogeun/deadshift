extends Node2D

enum RoundPhase { MIXING, ENDING_MIX, PICKING, REVEALING, RESULT }

const UI := preload("res://scripts/stage_ui.gd")
const DUEL_SCRIPT := preload("res://scripts/duel.gd")
const CUP_TEXTURE := preload("res://assets/carnival_cup.png")
const TOTAL_ROUNDS := 3
const SEARCHES_PER_ROUND := 2
const TOTAL_SEARCHES := TOTAL_ROUNDS * SEARCHES_PER_ROUND
const MIX_SECONDS := 10.0
const INITIAL_SWAP_SECONDS := 0.30
const FASTEST_SWAP_SECONDS := 0.18
const ACCELERATION_SECONDS := MIX_SECONDS - 3.0
const ACCELERATION_STEP_SECONDS := 0.5
const PICK_SECONDS := 5.0
const CUP_LIFT := Vector2(0, -72)
const CONTENT_LABEL_Y := 56.0
const SLOTS := [Vector2(300, 362), Vector2(560, 362), Vector2(820, 362)]
@export var duel_only := false

var cups: Array[Node2D] = []
var order: Array[int] = [0, 1, 2]
# Contents are indexed by cup identity, independently of its current slot.
var rounds_by_cup: Array[bool] = [true, false, false]
var phase := RoundPhase.MIXING
var round_labels: Array[Label] = []
var pick_buttons: Array[Button] = []
var swap_buttons: Array[Button] = []
var finish_button: Button
var next_button: Button
var skip_button: Button
var match_label: Label
var search_index := 0
var duel: CanvasLayer
var live_counts: Array[int] = [0, 0]
var ammo_labels: Array[Label] = []
var busy := false
var swaps := 0
var status: Label
var timer_label: Label
var phase_timer: Timer
var mode_label: Label
var swap_tween: Tween
var reveal_tween: Tween
var live_token: Node2D
@onready var shuffle_hands := $ShuffleHands

func _ready() -> void:
	RenderingServer.set_default_clear_color(UI.BACK)
	UI.glow(self, Rect2(0, 100, 1120, 610))
	UI.sign(UI.label(self, "SHELL GAME", Rect2(310, 29, 500, 36), 26, UI.IVORY, HORIZONTAL_ALIGNMENT_CENTER))
	match_label = UI.label(self, "", Rect2(310, 69, 500, 24), 16, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	UI.rule(self, Vector2(64, 107), 992)
	build_ammo_display()
	mode_label = _label("", Vector2(64, 130), 33, UI.IVORY)
	UI.emphasize(mode_label)
	status = _label("", Vector2(66, 182), 20, UI.MUTED)
	timer_label = _label("SHUFFLE  %02d s" % int(MIX_SECONDS), Vector2(846, 133), 29, UI.GOLD)
	UI.emphasize(timer_label)
	timer_label.size.x = 210
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	live_token = UI.make_round_token(self)
	build_cups()
	for slot in range(SLOTS.size()):
		var button := _button("", SLOTS[slot] + Vector2(-80, -77),
			select_cup.bind(slot), Vector2(160, 129))
		button.tooltip_text = ["Pick the left cup", "Pick the middle cup", "Pick the right cup"][slot]
		button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("hover", UI.plate(Color(1, 0.81, 0.45, 0.10), UI.GOLD, 9))
		button.add_theme_stylebox_override("pressed", UI.plate(Color(1, 0.81, 0.45, 0.22), UI.GOLD, 9))
		button.hide()
		pick_buttons.append(button)
	swap_buttons.append(_button("LEFT PAIR  /  A", Vector2(64,646), request_swap.bind(0, 1), Vector2(218,46)))
	swap_buttons.append(_button("OUTER CUPS  /  SPACE", Vector2(294,646), request_swap.bind(0, 2), Vector2(262,46)))
	swap_buttons.append(_button("RIGHT PAIR  /  L", Vector2(568,646), request_swap.bind(1, 2), Vector2(218,46)))
	finish_button = _button("END SHUFFLE", Vector2(832,646), finish_mixing, Vector2(224,46), true)
	next_button = _button("NEXT TURN", Vector2(418,646), advance_search, Vector2(284,46), true)
	next_button.hide()
	skip_button = _button("SKIP TO DUEL", Vector2(884, 179), start_duel, Vector2(172, 42))
	phase_timer = Timer.new()
	phase_timer.one_shot = true
	add_child(phase_timer)
	phase_timer.timeout.connect(on_phase_timeout)
	if duel_only:
		start_duel()
	else:
		deal_rounds()
		show_mixing_prompt()

func build_cups() -> void:
	for i in range(SLOTS.size()):
		var cup := Node2D.new()
		cup.position = SLOTS[i]
		var art := Sprite2D.new()
		art.texture = CUP_TEXTURE
		art.centered = false
		art.scale = Vector2(0.13, 0.13)
		# Align the visible bottom rim to the existing cup baseline.
		art.position = Vector2(-85, -92)
		cup.add_child(art)
		add_child(cup)
		cups.append(cup)
		var round_label := _label("", Vector2(-90, CONTENT_LABEL_Y), 20, Color.WHITE, cup)
		round_label.size = Vector2(180, 32)
		round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		round_label.add_theme_color_override("font_outline_color", Color("101a20"))
		round_label.add_theme_constant_override("outline_size", 6)
		round_labels.append(round_label)

func _process(_delta: float) -> void:
	if phase_timer.is_stopped():
		return
	var remaining := phase_timer.time_left
	var action := "PICK" if phase == RoundPhase.PICKING else "SHUFFLE"
	timer_label.text = "%s  %02d s" % [action, ceili(remaining)]
	timer_label.modulate = UI.RED if remaining <= 3.0 else UI.GOLD
	if phase == RoundPhase.MIXING and busy:
		swap_tween.set_speed_scale(INITIAL_SWAP_SECONDS / swap_duration_at(MIX_SECONDS - remaining))

func swap_duration_at(elapsed: float) -> float:
	var elapsed_step := floorf(elapsed / ACCELERATION_STEP_SECONDS) * ACCELERATION_STEP_SECONDS
	elapsed_step = clampf(elapsed_step, 0.0, ACCELERATION_SECONDS)
	return lerpf(INITIAL_SWAP_SECONDS, FASTEST_SWAP_SECONDS, elapsed_step / ACCELERATION_SECONDS)

func on_phase_timeout() -> void:
	if phase == RoundPhase.MIXING:
		phase = RoundPhase.ENDING_MIX
		timer_label.text = "SHUFFLE  00 s"
		if not busy:
			begin_picking()
	elif phase == RoundPhase.PICKING:
		GameAudio.play("dud")
		show_search_result("Time expired. No round earned.")

func build_ammo_display() -> void:
	for player in range(live_counts.size()):
		var x := 64.0 if player == 0 else 836.0
		var alignment := HORIZONTAL_ALIGNMENT_LEFT if player == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		UI.label(self, "PLAYER %d" % (player + 1), Rect2(x, 34, 220, 24), 17, UI.GOLD, alignment)
		var tally := UI.label(self, "", Rect2(x, 59, 220, 30), 23, UI.IVORY, alignment)
		UI.emphasize(tally)
		ammo_labels.append(tally)
		update_ammo_display(player)

func update_ammo_display(player: int) -> void:
	ammo_labels[player].text = "LIVE ROUNDS  %d" % live_counts[player]

func _label(caption: String, pos: Vector2, font_size: int, color: Color, parent: Node = self) -> Label:
	return UI.label(parent, caption, Rect2(pos, Vector2.ZERO), font_size, color)

func _button(caption: String, pos: Vector2, action: Callable, dimensions: Vector2, primary := false) -> Button:
	return UI.button(self, caption, Rect2(pos, dimensions), action, primary)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	if key.keycode == KEY_SHIFT or key.physical_keycode == KEY_SHIFT:
		if key.location == KEY_LOCATION_LEFT:
			request_swap(0, 1)
		elif key.location == KEY_LOCATION_RIGHT:
			request_swap(1, 2)
		elif phase == RoundPhase.MIXING:
			status.text = "If Shift does not respond, use A or L."
		return
	match key.physical_keycode:
		KEY_A:
			request_swap(0, 1)
		KEY_L:
			request_swap(1, 2)
		KEY_SPACE:
			request_swap(0, 2)

func show_mixing_prompt() -> void:
	update_roles()
	mode_label.text = "Player %d, shuffle the cups" % mixing_player()
	status.text = "Watch the marked cup. The first swap hides the live round."
	finish_button.disabled = true

func request_swap(left_slot: int, right_slot: int) -> bool:
	if busy or phase != RoundPhase.MIXING:
		return false
	busy = true
	finish_button.disabled = true
	if swaps == 0:
		phase_timer.start(MIX_SECONDS)
		for label in round_labels:
			label.hide()
		status.text = "Use Shift for adjacent cups, or Space for the outer cups."
	var first := cups[order[left_slot]]
	var second := cups[order[right_slot]]
	var from: Vector2 = SLOTS[left_slot]
	var to: Vector2 = SLOTS[right_slot]
	# Commit the permutation only after both visual movements complete.
	swap_tween = create_tween()
	# Scale the existing tween so a speed change preserves its current position.
	var swap_seconds := swap_duration_at(MIX_SECONDS - phase_timer.time_left)
	swap_tween.set_speed_scale(INITIAL_SWAP_SECONDS / swap_seconds)
	swap_tween.tween_method(func(t: float):
		first.position = from.lerp(to, t) + Vector2(0, -sin(t * PI) * 66)
		second.position = to.lerp(from, t) + Vector2(0, sin(t * PI) * 66)
		shuffle_hands.pose(first.position, second.position, t), 0.0, 1.0, INITIAL_SWAP_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	swap_tween.finished.connect(func():
		shuffle_hands.finish_shuffle()
		var previous := order[left_slot]
		order[left_slot] = order[right_slot]
		order[right_slot] = previous
		swaps += 1
		GameAudio.play("swap")
		busy = false
		if phase == RoundPhase.ENDING_MIX:
			begin_picking()
		else:
			finish_button.disabled = false
	)
	return true

func deal_rounds() -> void:
	rounds_by_cup.shuffle()
	for cup_id in range(cups.size()):
		var label := round_labels[cup_id]
		label.position.y = CONTENT_LABEL_Y
		label.text = "● LIVE ROUND"
		label.modulate = UI.GOLD
		label.visible = rounds_by_cup[cup_id]

func finish_mixing() -> void:
	if busy or phase != RoundPhase.MIXING or swaps == 0:
		return
	begin_picking()

func begin_picking() -> void:
	phase = RoundPhase.PICKING
	GameAudio.play("pick")
	phase_timer.start(PICK_SECONDS)
	timer_label.text = "PICK  %02d s" % int(PICK_SECONDS)
	timer_label.modulate = UI.GOLD
	for button in swap_buttons:
		button.hide()
	finish_button.hide()
	for button in pick_buttons:
		button.show()
	mode_label.text = "Player %d, pick a cup" % finding_player()
	status.text = "Click a cup on the table."

func select_cup(slot: int) -> void:
	if phase != RoundPhase.PICKING or slot < 0 or slot >= order.size():
		return
	phase = RoundPhase.REVEALING
	phase_timer.stop()
	timer_label.text = ""
	for button in pick_buttons:
		button.hide()
	status.text = ""
	mode_label.text = "Revealing the cup…"

	var cup_id := order[slot]
	var player := finding_player() - 1
	var is_live := rounds_by_cup[cup_id]
	if is_live:
		live_counts[player] += 1
	var cup := cups[cup_id]
	live_token.position = cup.position + Vector2(0, 32)
	live_token.visible = is_live
	reveal_tween = create_tween()
	reveal_tween.tween_property(cup, "position", cup.position + CUP_LIFT, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	reveal_tween.finished.connect(func():
		if is_live:
			update_ammo_display(player)
		var label := round_labels[cup_id]
		label.position.y = CONTENT_LABEL_Y - CUP_LIFT.y
		label.text = "● LIVE ROUND" if is_live else "EMPTY"
		label.modulate = UI.GOLD if is_live else UI.MUTED
		label.show()
		GameAudio.play("live" if is_live else "dud")
		show_search_result("Live round found" if is_live else "Empty cup")
	)

func show_search_result(result_text: String) -> void:
	phase = RoundPhase.RESULT
	phase_timer.stop()
	timer_label.text = ""
	for button in pick_buttons:
		button.hide()
	mode_label.text = result_text
	if search_index == TOTAL_SEARCHES - 1:
		match_label.text = "%d ROUNDS COMPLETE  /  %d SEARCHES" % [TOTAL_ROUNDS, TOTAL_SEARCHES]
		status.text = "The rounds you earned are ready for the duel."
		next_button.text = "ENTER THE DUEL"
	elif search_index % SEARCHES_PER_ROUND == 0:
		status.text = "The shuffler and finder trade places."
		next_button.text = "SWITCH ROLES"
	else:
		status.text = "Round %d complete." % round_number()
		next_button.text = "START ROUND %d" % (round_number() + 1)
	next_button.show()

func round_number() -> int:
	return floori(float(search_index) / SEARCHES_PER_ROUND) + 1

func mixing_player() -> int:
	return search_index % SEARCHES_PER_ROUND + 1

func finding_player() -> int:
	return 3 - mixing_player()

func update_roles() -> void:
	match_label.text = "ROUND %d / %d   ·   SEARCH %d / %d" % [
		round_number(), TOTAL_ROUNDS, search_index % SEARCHES_PER_ROUND + 1, SEARCHES_PER_ROUND
	]

func advance_search() -> void:
	if phase != RoundPhase.RESULT or duel != null:
		return
	if search_index == TOTAL_SEARCHES - 1:
		start_duel()
		return
	search_index += 1
	reset_cups()

func start_duel() -> void:
	if duel != null:
		return
	phase_timer.stop()
	for motion in [swap_tween, reveal_tween]:
		if motion and motion.is_running():
			motion.kill()
	busy = false
	phase = RoundPhase.RESULT
	shuffle_hands.finish_shuffle()
	skip_button.hide()
	var next_duel := DUEL_SCRIPT.new()
	next_duel.setup(live_counts)
	next_duel.restart_requested.connect(restart_match)
	duel = next_duel
	set_process_input(false)
	add_child(next_duel)
	next_duel.begin_loading()

func restart_match() -> void:
	if duel == null:
		return
	duel.set_process_input(false)
	duel.queue_free()
	duel = null
	search_index = 0
	live_counts.fill(0)
	if duel_only:
		start_duel()
		return
	for player in range(ammo_labels.size()):
		update_ammo_display(player)
	reset_cups()
	skip_button.show()
	set_process_input(true)

func reset_cups() -> void:
	if busy or phase == RoundPhase.REVEALING:
		return
	live_token.hide()
	order.assign([0,1,2])
	for i in range(cups.size()):
		cups[i].position = SLOTS[i]
	swaps = 0
	phase_timer.stop()
	timer_label.text = "SHUFFLE  %02d s" % int(MIX_SECONDS)
	timer_label.modulate = UI.GOLD
	phase = RoundPhase.MIXING
	deal_rounds()
	for button in pick_buttons:
		button.hide()
	for button in swap_buttons:
		button.show()
	finish_button.show()
	next_button.hide()
	show_mixing_prompt()
