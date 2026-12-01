extends SceneTree
var game
func _initialize() -> void:
 call_deferred("run")
func key(code: int, location := 0, echo := false) -> void:
 var event := InputEventKey.new()
 event.keycode = code
 event.physical_keycode = code
 event.location = location
 event.pressed = true
 event.echo = echo
 game._input(event)
func run() -> void:
 game = load("res://main.tscn").instantiate()
 root.add_child(game)
 assert(game.swaps == 0 and game.phase_timer.is_stopped())
 key(KEY_SHIFT, KEY_LOCATION_LEFT)
 assert(game.busy)
 key(KEY_SHIFT, KEY_LOCATION_RIGHT)
 game.reset_cups()
 await create_timer(0.4).timeout
 assert(game.order == [1,0,2] and game.swaps == 1)
 key(KEY_SHIFT, KEY_LOCATION_RIGHT, true)
 assert(not game.busy)
 key(KEY_SHIFT, KEY_LOCATION_RIGHT)
 await create_timer(0.4).timeout
 assert(game.order == [1,2,0] and game.swaps == 2)
 for i in range(3):
  assert(game.cups[game.order[i]].position.is_equal_approx(game.SLOTS[i]))
 game.reset_cups()
 key(KEY_SHIFT)
 assert(not game.busy and game.swaps == 0)
 key(KEY_A)
 await create_timer(0.4).timeout
 assert(game.order == [1,0,2])
 key(KEY_L)
 await create_timer(0.4).timeout
 assert(game.order == [1,2,0])
 var middle_position: Vector2 = game.cups[2].position
 key(KEY_SPACE)
 key(KEY_SPACE)
 await create_timer(0.4).timeout
 assert(game.order == [0,2,1] and game.swaps == 3)
 assert(game.cups[2].position == middle_position)
 key(KEY_SPACE, 0, true)
 assert(not game.busy and game.swaps == 3)
 assert(game.rounds_by_cup.count(true) == 1 and game.rounds_by_cup.count(false) == 2)
 assert(game.round_labels.all(func(label): return not label.visible))
 var live_cup: int = game.rounds_by_cup.find(true)
 var live_slot: int = game.order.find(live_cup)
 game.select_cup(live_slot)
 assert(not game.round_labels[live_cup].visible)
 game.finish_button.pressed.emit()
 key(KEY_SPACE)
 assert(not game.busy and game.order == [0,2,1])
 game.pick_buttons[live_slot].pressed.emit()
 assert(game.phase_timer.is_stopped() and not game.next_button.visible)
 game.pick_buttons[(live_slot + 1) % 3].pressed.emit()
 await game.reveal_tween.finished
 assert(game.mode_label.text == "Live round found" and game.live_token.visible)
 assert(game.cups[live_cup].position.is_equal_approx(game.SLOTS[live_slot] + game.CUP_LIFT))
 assert(game.round_labels.filter(func(label): return label.visible).size() == 1)
 assert(game.ammo_labels[0].text == "LIVE ROUNDS  0")
 assert(game.ammo_labels[1].text == "LIVE ROUNDS  1")
 game.next_button.pressed.emit()
 assert(game.round_labels.filter(func(label): return label.visible).size() == 1)
 assert(not game.live_token.visible)
 assert(game.finish_button.disabled and game.finish_button.visible)
 assert(game.ammo_labels[1].text == "LIVE ROUNDS  1")
 var mixed := [1, 0]
 var found := [0, 1]
 for search in range(1, 6):
  assert(game.search_index == search)
  assert(game.round_number() == floori(search / 2.0) + 1)
  var mixer: int = game.mixing_player()
  var finder: int = game.finding_player()
  assert(mixer == search % 2 + 1 and finder == 3 - mixer)
  mixed[mixer - 1] += 1
  found[finder - 1] += 1
  game.next_button.pressed.emit()
  assert(game.search_index == search and not game.next_button.visible)
  key(KEY_SPACE)
  await game.swap_tween.finished
  game.finish_button.pressed.emit()
  assert(game.mode_label.text == "Player %d, pick a cup" % finder)
  var choose_live: bool = game.round_number() % 2 == 1
  var selected_cup: int = game.rounds_by_cup.find(choose_live)
  var selected_slot: int = game.order.find(selected_cup)
  game.pick_buttons[selected_slot].pressed.emit()
  await game.reveal_tween.finished
  assert(game.next_button.visible and game.live_token.visible == choose_live)
  if not choose_live:
   assert(game.mode_label.text == "Empty cup" and game.live_counts == [1, 1])
  if search < 5:
   game.next_button.pressed.emit()
 assert(mixed == [3, 3] and found == [3, 3])
 assert(game.match_label.text == "3 ROUNDS COMPLETE  /  6 SEARCHES")
 assert(game.next_button.text == "ENTER THE DUEL")
 for label in game.ammo_labels:
  assert(label.text == "LIVE ROUNDS  2")
 game.next_button.pressed.emit()
 var duel = game.duel
 assert(duel != null and duel.turn in [0, 1])
 assert(duel.loading and not duel.hint_label.visible)
 var chamber_order: Array = duel.chambers.duplicate(true)
 duel.stage_shot()
 assert(not duel.shot_pending and duel.spent == [0, 0])
 await duel.loading_tween.finished
 assert(not duel.loading and duel.hint_label.visible)
 assert(duel.chambers == chamber_order)
 assert(duel.get_child(0).size == root.get_visible_rect().size)
 assert(duel.loaded == [6, 6])
 for magazine in duel.chambers:
  assert(magazine.size() == 6 and magazine.count(duel.Chamber.LIVE) == 2 and magazine.count(duel.Chamber.DUD) == 4)
 var starter: int = duel.turn
 var live: int = duel.Chamber.LIVE
 var dud: int = duel.Chamber.DUD
 duel.chambers[starter] = [dud, dud, live, live, dud, dud]
 duel.chambers[1 - starter] = [live, dud, live, dud, dud, dud]
 duel.resolve_turn(0.20)
 assert(duel.turn == 1 - starter and duel.spent[starter] == 1 and not duel.finished)
 assert(duel.loaded[starter] == 5 and duel.result_label.text.ends_with("Dud misfired"))
 duel.resolve_turn(0.80)
 assert(duel.turn == starter and duel.spent[1 - starter] == 1 and not duel.finished)
 duel.resolve_turn(0.20)
 assert(duel.turn == 1 - starter and duel.spent[starter] == 2 and not duel.finished)
 assert(duel.loaded[starter] == 4)
 duel.resolve_turn(0.20)
 assert(duel.turn == starter and duel.spent[1 - starter] == 2 and not duel.finished)
 duel.resolve_turn(0.79)
 assert(duel.finished and duel.winner == starter and duel.spent[starter] == 3)
 duel.resolve_turn(0.0)
 assert(duel.spent[starter] == 3)
 duel.restart_button.pressed.emit()
 assert(game.search_index == 0 and game.round_number() == 1 and game.swaps == 0)
 for label in game.ammo_labels:
  assert(label.text == "LIVE ROUNDS  0")
 assert(game.phase_timer.is_stopped() and game.timer_label.text == "SHUFFLE  10 s")
 assert(is_equal_approx(game.swap_duration_at(0.49), 0.30))
 assert(is_equal_approx(game.swap_duration_at(0.5), 0.30 - 0.12 / 14.0))
 assert(game.swap_duration_at(6.99) > 0.18)
 assert(is_equal_approx(game.swap_duration_at(7.0), 0.18))
 assert(is_equal_approx(game.swap_duration_at(9.99), 0.18))
 key(KEY_SPACE)
 assert(game.phase_timer.wait_time == 10.0)
 var moving_swap: Tween = game.swap_tween
 moving_swap.pause()
 moving_swap.custom_step(0.05)
 var elapsed_before: float = moving_swap.get_total_elapsed_time()
 game.phase_timer.start(3.0)
 game._process(0.0)
 assert(game.swap_tween == moving_swap)
 assert(is_equal_approx(moving_swap.get_total_elapsed_time(), elapsed_before))
 moving_swap.custom_step(0.05)
 assert(is_equal_approx(moving_swap.get_total_elapsed_time() - elapsed_before, 0.05 * 0.30 / 0.18))
 moving_swap.play()
 game.phase_timer.start(0.02)
 await game.phase_timer.timeout
 assert(game.busy and game.timer_label.text == "SHUFFLE  00 s")
 await game.swap_tween.finished
 assert(game.phase_timer.wait_time == 5.0 and game.pick_buttons[0].visible)
 key(KEY_SPACE)
 assert(game.swaps == 1 and not game.busy)
 game.phase_timer.start(0.02)
 await game.phase_timer.timeout
 assert(game.mode_label.text == "Time expired. No round earned.")
 game.pick_buttons[0].pressed.emit()
 assert(game.next_button.visible and not game.pick_buttons[0].visible)
 for label in game.ammo_labels:
  assert(label.text == "LIVE ROUNDS  0")
 game.next_button.pressed.emit()
 assert(game.search_index == 1 and game.phase_timer.is_stopped())
 var duel_script = load("res://scripts/duel.gd")
 var drawn = duel_script.new()
 var none: Array[int] = [0, 0]
 drawn.setup(none)
 root.add_child(drawn)
 assert(drawn.chambers[0].count(drawn.Chamber.DUD) == 6 and drawn.chambers[1].count(drawn.Chamber.DUD) == 6)
 var first_turn: int = drawn.turn
 var trial_seed := 0
 seed(trial_seed)
 while randf() < 0.20:
  trial_seed += 1
  seed(trial_seed)
 seed(trial_seed)
 var space := InputEventKey.new()
 space.keycode = KEY_SPACE
 space.physical_keycode = KEY_SPACE
 space.pressed = true
 root.push_input(space)
 assert(drawn.shot_pending and drawn.spent == [0, 0] and drawn.turn == first_turn)
 root.push_input(space)
 var suspense: Tween = drawn.shot_tween
 await suspense.finished
 assert(not drawn.shot_pending and drawn.spent[first_turn] == 1 and drawn.turn == 1 - first_turn)
 space.echo = true
 root.push_input(space)
 assert(not drawn.shot_pending and drawn.spent[1 - first_turn] == 0)
 for shot in range(11):
  drawn.resolve_turn(0.99)
 assert(drawn.finished and drawn.winner == -1 and drawn.spent == [6, 6])
 assert(drawn.loaded == [0, 0] and drawn.turn_label.text == "Draw")
 drawn.queue_free()
 var dud_win = duel_script.new()
 var three_live: Array[int] = [0, 3]
 dud_win.setup(three_live)
 assert(dud_win.chambers[0].count(dud_win.Chamber.DUD) == 6)
 assert(dud_win.chambers[1].count(dud_win.Chamber.LIVE) == 3 and dud_win.chambers[1].count(dud_win.Chamber.DUD) == 3)
 root.add_child(dud_win)
 dud_win.turn = 0
 dud_win.resolve_turn(0.19)
 assert(dud_win.finished and dud_win.winner == 0)
 dud_win.queue_free()
 await create_timer(0.55).timeout
 print("PASS: cup lift, live-only scoring, full cylinders, live and dud fire rates, draw and restart")
 game.queue_free()
 quit()
