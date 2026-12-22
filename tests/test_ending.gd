extends SceneTree
## 엔딩 판정 최소판(#55) 헤드리스 테스트.
##
## 실행: godot --headless --path . --script tests/test_ending.gd
## 하나라도 실패하면 종료 코드 1로 끝난다.
##
## 1. 판정 규칙: 호감도 84/85 경계 × 단서 유무 × 열린 선택지 선택 여부
## 2. 배드 엔딩 힌트 4가지
## 3. 단서 얻기: 승호의 봉사 이야기 장면, 안내문은 처음 한 번만
## 4. 선택지 잠금: [#show_locked] 는 회색 잠금, 태그가 없으면 예전처럼 숨김, 버튼 재사용 시 초기화
## 5. 엔딩 씬 자동 진행: 해피 / 노멀(선택 안 함) / 노멀(단서 없음, 잠긴 선택지 확인) / 배드 → 타이틀 도착, 새 게임 상태
##
## 자동 입력: 대사 넘기기와 카드의 버튼은 Enter(ui_accept), 선택지는 마우스 클릭.
## 엔딩 스크립트·엔딩 씬은 GameState autoload 를 쓰므로 preload 하지 않고 실행 중에 load 한다
## (스크립트를 preload 하면 autoload 가 등록되기 전에 컴파일돼 실패한다).

const SaveSandbox = preload("res://tests/save_sandbox.gd")
const ENDING_SCENE_PATH: String = "res://scenes/ending.tscn"
const ENDING_SCRIPT_PATH: String = "res://scripts/ending.gd"
const TITLE_SCENE_PATH: String = "res://scenes/title.tscn"
const ACTIVITIES_PATH: String = "res://dialogue/weekend/activities.dialogue"
const CLUE: String = "clue_eunbyeol_volunteer"
const OPENED: String = "moment_eunbyeol_opened"
const MIN_AFFECTION: int = 85
const TIME_SCALE: float = 10.0
const TIMEOUT_MSEC: int = 120000

var _failures: int = 0
var _checks: int = 0
var _game_state: Node
var _ending_script: GDScript


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 씬을 열면 자동 저장이 되므로, 플레이어의 실제 저장(user://saves) 대신 테스트 전용 폴더를 쓴다 (#79)
	SaveSandbox.use(self, "ending")
	_game_state = root.get_node("GameState")
	_ending_script = load(ENDING_SCRIPT_PATH)
	Engine.time_scale = TIME_SCALE
	_test_decide()
	_test_bad_hints()
	await _test_hint_lines()
	await _test_clue_scene()
	await _test_locked_choices()
	# 호감도, 단서 있음?, 고를 선택지 번호, 기대 엔딩
	await _test_ending_scene("해피: 호감도 90, 단서 있음, 열린 선택지(1번) 선택", 90, true, 0, "happy")
	await _test_ending_scene("노멀: 호감도 90, 단서 있음, 열린 선택지를 고르지 않음(2번)", 90, true, 1, "normal")
	await _test_ending_scene("노멀: 호감도 90, 단서 없음 (1번은 잠김, 2번 선택)", 90, false, 1, "normal")
	await _test_ending_scene("배드: 호감도 84, 단서 있음, 열린 선택지(1번) 선택", 84, true, 0, "bad")
	_finish()


# --- 1. 판정 규칙 ---

func _test_decide() -> void:
	print("[판정 규칙 decide]")
	var rule: Dictionary = _ending_script.load_rules(_ending_script.RULES_PATH).get("eunbyeol", {})
	_check(int(rule.get("min_affection", -1)) == MIN_AFFECTION, "규칙 파일의 기준 호감도 %d" % MIN_AFFECTION)
	_check(rule.get("clues", []) == [CLUE], "규칙 파일의 단서 목록 [%s]" % CLUE)
	# [호감도, 단서 모두 있음, 열린 선택지 선택] → 기대
	var cases: Array = [
		[84, true, true, "bad"], [84, false, false, "bad"], [0, true, true, "bad"],
		[85, true, true, "happy"], [100, true, true, "happy"],
		[85, true, false, "normal"], [85, false, true, "normal"], [100, false, false, "normal"],
	]
	for c in cases:
		var kind: String = _ending_script.decide(c[0], MIN_AFFECTION, c[1], c[2])
		_check(kind == c[3], "호감도 %d, 단서 %s, 열린 선택 %s → %s (실제 %s)" % [c[0], c[1], c[2], c[3], kind])

	# judge() 는 GameState 를 읽는다
	var ending: Control = _ending_script.new()
	ending.rules = _ending_script.load_rules(_ending_script.RULES_PATH)
	for c in cases:
		_game_state.start_new_game()
		_game_state.affection["eunbyeol"] = c[0]
		if c[1]:
			_game_state.set_flag(CLUE, true)
		if c[2]:
			_game_state.set_flag(OPENED, true)
		_check(ending.judge() == c[3], "judge(): 호감도 %d, 단서 %s, 열린 선택 %s → %s" % [c[0], c[1], c[2], c[3]])
	ending.free()
	_game_state.start_new_game()


# --- 2. 배드 힌트 ---

func _test_bad_hints() -> void:
	print("[배드 엔딩 힌트]")
	var ending: Control = _ending_script.new()
	ending.rules = _ending_script.load_rules(_ending_script.RULES_PATH)
	var hints: Dictionary = ending.get_rule().get("bad_hints", {})
	_check(hints.keys().size() == 4 and hints.values().all(func(h): return String(h) != "" and not String(h).contains("\n")), "힌트 4가지, 모두 비어 있지 않은 한 줄")

	_game_state.start_new_game()
	_check(ending.get_bad_hint() == hints["no_appointment"], "약속 없음 → no_appointment")
	_game_state.set_appointment("eunbyeol")
	_check(ending.get_bad_hint() == hints["appointment_skipped"], "약속만 하고 데이트 안 함 → appointment_skipped")
	_game_state.mark_appointment_done()
	_game_state.set_flag("date_result_eunbyeol", "fail")
	_check(ending.get_bad_hint() == hints["date_failed"], "데이트 실패 → date_failed")
	_game_state.set_flag("date_result_eunbyeol", "success")
	_check(ending.get_bad_hint() == hints["low_affection"], "데이트 성공했지만 호감도 부족 → low_affection")
	_check(_unique(hints.values()), "네 힌트 문구가 서로 다름")
	ending.free()
	_game_state.start_new_game()


## 네 힌트가 실제 카드 Label 에서 각각 한 줄인지 본다.
func _test_hint_lines() -> void:
	print("[배드 힌트: 카드에서 한 줄]")
	var packed: PackedScene = load(ENDING_SCENE_PATH)
	var holder: Control = packed.instantiate()
	root.add_child(holder) # 이 씬은 스스로 진행을 시작하지만 카드 Label 만 쓴다
	holder.set_process_input(false)
	await process_frame
	var label: Label = holder.card_text
	holder.card_panel.visible = true
	var hints: Dictionary = holder.get_rule().get("bad_hints", {})
	for key in hints:
		label.text = hints[key]
		await process_frame
		await process_frame
		_check(label.get_line_count() == 1, "힌트 %s 가 카드에서 한 줄 (%d줄, 폭 %d)" % [key, label.get_line_count(), int(label.size.x)])
	holder.queue_free()
	await process_frame
	current_scene = null
	_game_state.start_new_game()


func _unique(values: Array) -> bool:
	for i in values.size():
		if values.find(values[i]) != i:
			return false
	return true


# --- 3. 단서 ---

func _test_clue_scene() -> void:
	print("[단서: 승호의 봉사 이야기 (friends 장면)]")
	var resource: Resource = load(ACTIVITIES_PATH)
	_game_state.start_new_game()
	_check(not _game_state.has_flag(CLUE), "처음에는 단서 없음")
	var first := await _read_scene(resource, "friends")
	_check(_game_state.get_flag(CLUE) == true, "장면을 보면 단서 플래그가 켜짐")
	_check(first.any(func(t): return t.contains("단서를 얻었다")), "처음에는 단서 안내문이 나옴 (%s)" % [first])
	var second := await _read_scene(resource, "friends")
	_check(not second.any(func(t): return t.contains("단서를 얻었다")), "두 번째부터는 안내문이 다시 나오지 않음")
	_check(_game_state.get_flag(CLUE) == true, "단서는 그대로 켜져 있음")
	var study := await _read_scene(resource, "study")
	_check(study.size() > 0, "공부 장면은 그대로 재생됨")
	_game_state.start_new_game()
	await _read_scene(resource, "study")
	_check(not _game_state.has_flag(CLUE), "공부 장면으로는 단서를 얻지 못함")
	_game_state.start_new_game()


## 대본의 제목부터 끝까지 읽어 대사 문구들을 돌려준다 (선택지가 없는 장면용).
func _read_scene(resource: Resource, title: String) -> Array:
	var texts: Array = []
	var line = await root.get_node("DialogueManager").get_next_dialogue_line(resource, title, [])
	while line != null:
		texts.append(line.text)
		line = await root.get_node("DialogueManager").get_next_dialogue_line(resource, line.next_id, [])
	return texts


# --- 4. 선택지 잠금 ---

const LOCK_TEST_SCRIPT: String = """
~ start
주인공: 질문
- 잠긴 선택지 [#show_locked] [if GameState.has_flag("test_open")]
	주인공: 열림
- 숨는 선택지 [if GameState.has_flag("test_open")]
	주인공: 숨김
- 항상 있는 선택지
	주인공: 일반
=> END

~ all_open
주인공: 질문
- 첫째
	주인공: 첫째
- 둘째
	주인공: 둘째
- 셋째
	주인공: 셋째
=> END
"""

func _test_locked_choices() -> void:
	print("[선택지 잠금: dialogue_player.gd, choice_button.gd]")
	# 엔딩 씬에서 대사 재생기(DialoguePlayer)만 떼어 쓴다. 엔딩 진행은 시작하지 않는다
	# 재생기가 대화창 테마(ui/dialogue_theme.tres)를 자기 노드에 가지므로(#84) 보통 버튼 글씨 알파는 그 테마의 0.88 이다
	var packed: PackedScene = load(ENDING_SCENE_PATH)
	var holder: Node = packed.instantiate()
	var player: Control = holder.get_node("DialoguePlayer")
	holder.remove_child(player)
	holder.free()
	root.add_child(player)
	await process_frame

	var resource: Resource = root.get_node("DialogueManager").create_resource_from_text(LOCK_TEST_SCRIPT)
	_game_state.start_new_game()
	player.play(resource, "start")
	await _wait_for_choices(player)
	var visible_buttons: Array = player.choice_buttons.filter(func(b): return b.visible)
	_check(visible_buttons.size() == 2, "[#show_locked] 는 잠가서 보이고, 태그 없는 조건부 선택지는 숨김 (보이는 버튼 %d개)" % visible_buttons.size())
	var locked_button: Button = player.choice_buttons[0]
	_check(locked_button.text == "잠긴 선택지" and locked_button.locked and locked_button.disabled, "첫 버튼: 잠김 + disabled")
	_check(not player.choice_buttons[1].locked and not player.choice_buttons[1].disabled and player.choice_buttons[1].text == "항상 있는 선택지", "둘째 버튼: 항상 있는 선택지, 잠기지 않음")
	_check(locked_button.get_theme_color("font_color").a < 0.5 and player.choice_buttons[1].get_theme_color("font_color").a >= 0.8, "잠긴 버튼 글씨는 회색(흐림), 보통 버튼은 그대로")
	_click(locked_button.get_global_rect().get_center())
	for i in 10:
		await process_frame
	_check(player.is_choosing and player.offered_responses.size() == 2, "잠긴 선택지를 눌러도 진행되지 않음")
	# 이중 방어: 잠긴 응답을 직접 넘겨도 무시
	player._on_choice_pressed(0)
	_check(player.is_choosing and player.offered_responses.size() == 2, "잠긴 응답을 직접 골라도 무시됨 (이중 방어)")
	_click(player.choice_buttons[1].get_global_rect().get_center())
	await _wait_for_end(player)
	_check(not player.is_playing, "잠기지 않은 선택지를 고르면 진행되어 장면이 끝남")

	# 같은 버튼을 다시 쓰면 잠김이 초기화된다
	player.play(resource, "all_open")
	await _wait_for_choices(player)
	var all_free: bool = player.choice_buttons.all(func(b): return b.visible and not b.locked and not b.disabled)
	_check(all_free, "다음 선택지에서는 버튼 3개가 모두 잠기지 않음 (잠김 초기화)")
	_check(player.choice_buttons[0].get_theme_color("font_color").a >= 0.8, "글씨 색도 되돌아옴")
	_click(player.choice_buttons[2].get_global_rect().get_center())
	await _wait_for_end(player)

	# 조건이 맞으면 같은 선택지가 열린다
	_game_state.set_flag("test_open", true)
	player.play(resource, "start")
	await _wait_for_choices(player)
	var opened: Array = player.choice_buttons.filter(func(b): return b.visible)
	_check(opened.size() == 3 and opened.all(func(b): return not b.locked and not b.disabled), "조건이 맞으면 3개 모두 열림")
	player.queue_free()
	await process_frame
	_game_state.start_new_game()


## 선택 뒤 이어지는 대사를 Enter 로 넘기며 장면이 끝나길 기다린다.
func _wait_for_end(player: Control) -> void:
	var start := Time.get_ticks_msec()
	while player.is_playing and Time.get_ticks_msec() - start < 20000:
		if player.is_active and not player.is_transitioning and not player.is_choosing:
			_press_enter()
		await create_timer(0.05, true, false, true).timeout


## 질문 대사를 Enter 로 넘겨 선택지가 다 올라올 때까지 기다린다.
func _wait_for_choices(player: Control) -> void:
	var start := Time.get_ticks_msec()
	while not (player.is_choosing and player.choice_container.modulate.a >= 0.99) and Time.get_ticks_msec() - start < 20000:
		if player.is_active and not player.is_transitioning and not player.is_choosing:
			_press_enter()
		await create_timer(0.05, true, false, true).timeout


## 조건이 참이 될 때까지 기다린다 (실제 시간 제한 있음).
func _wait_for(condition: Callable) -> void:
	var start := Time.get_ticks_msec()
	while not condition.call() and Time.get_ticks_msec() - start < TIMEOUT_MSEC:
		await create_timer(0.05, true, false, true).timeout


# --- 5. 엔딩 씬 자동 진행 ---

func _test_ending_scene(label: String, affection: int, has_clue: bool, pick: int, expected: String) -> void:
	print("[엔딩 씬 진행] " + label)
	_game_state.start_new_game()
	_game_state.affection["eunbyeol"] = affection
	if has_clue:
		_game_state.set_flag(CLUE, true)

	var log := {"phases": [], "decided": "", "card_kind": "", "card_text": "", "card_title": "", "finished": false, "timed_out": false, "locked_seen": false}
	# 첫 단계 시그널을 놓치지 않도록 트리에 들어올 때 연결한다
	var on_added := func(node: Node):
		if node.scene_file_path == ENDING_SCENE_PATH and node.has_signal("ending_decided"):
			node.phase_started.connect(func(phase): log["phases"].append(phase))
			node.ending_decided.connect(func(kind): log["decided"] = kind)
			node.card_shown.connect(func(kind, text):
				log["card_kind"] = kind
				log["card_text"] = text
				log["card_title"] = node.card_title.text)
			node.ending_finished.connect(func(): log["finished"] = true)
	node_added.connect(on_added)
	change_scene_to_file(ENDING_SCENE_PATH)
	await process_frame
	await process_frame
	node_added.disconnect(on_added)
	var ending: Control = current_scene
	_check(ending != null and ending.scene_file_path == ENDING_SCENE_PATH and ending.has_signal("ending_decided"), "엔딩 씬이 열리고 스크립트가 붙어 있음")
	if ending == null or not ending.has_signal("ending_decided"):
		return

	var player: Control = ending.dialogue_player
	var clicked_locked := false
	var start := Time.get_ticks_msec()
	while not _at_title():
		if Time.get_ticks_msec() - start > TIMEOUT_MSEC:
			log["timed_out"] = true
			break
		if not log["finished"] and is_instance_valid(ending):
			if ending.card_panel.visible:
				if ending.card_panel.modulate.a >= 0.99 and not ending.title_button.disabled:
					_press_enter()
			elif player.is_choosing:
				if player.choice_container.modulate.a >= 0.99 and player.offered_responses.size() > 0:
					var first: Button = player.choice_buttons[0]
					if not has_clue:
						# 단서가 없으면 1번은 회색으로 잠긴 채 보이고, 눌러도 진행되지 않는다
						log["locked_seen"] = first.visible and first.locked and first.disabled and first.text != ""
						if not clicked_locked:
							clicked_locked = true
							_click(first.get_global_rect().get_center())
							for i in 10:
								await process_frame
							_check(player.is_choosing and not _game_state.has_flag(OPENED), "잠긴 1번을 눌러도 진행되지 않고 플래그가 남지 않음")
					else:
						log["locked_seen"] = first.locked
					_click(player.choice_buttons[pick].get_global_rect().get_center())
			elif player.is_active and not player.is_transitioning:
				_press_enter()
		await create_timer(0.05, true, false, true).timeout
	_check(not log["timed_out"], "제한 시간 안에 끝까지 진행")
	_check(log["phases"] == ["moment", "ending_scene", "card"], "결정적 순간 → 엔딩 장면 → 카드 순서 (%s)" % [log["phases"]])
	_check(log["decided"] == expected and log["card_kind"] == expected, "엔딩 %s (판정 %s, 카드 %s)" % [expected, log["decided"], log["card_kind"]])
	_check(_ending_names().get(expected, "?") == log["card_title"], "카드 제목 '%s'" % log["card_title"])
	_check(log["card_text"].contains("은별 호감도  %d" % affection), "카드에 최종 호감도 %d" % affection)
	if has_clue:
		_check(log["locked_seen"] == false, "단서가 있으면 1번 선택지가 열려 있음")
	else:
		_check(log["locked_seen"] == true, "단서가 없으면 1번 선택지가 잠겨 보임")
	var hint_shown: bool = log["card_text"].contains("[자리표시]")
	if expected == "bad":
		_check(hint_shown, "배드 엔딩 카드에 힌트 한 줄이 있음")
		_check(log["card_text"].contains(_ending_names().get("hint_no_appointment", "?")), "약속이 없었으니 '약속 없음' 힌트")
	else:
		_check(not hint_shown, "해피·노멀 카드에는 힌트가 없음")
	_check(log["finished"], "ending_finished 시그널이 나옴")
	_check(_at_title(), "타이틀에 도착: %s" % (current_scene.scene_file_path if current_scene else "(없음)"))
	_check(_game_state.get_affection("eunbyeol") == 30 and not _game_state.has_flag(CLUE) and not _game_state.has_flag(OPENED), "새 게임 상태로 돌아옴 (은별 호감도 %d, 플래그 %s)" % [_game_state.get_affection("eunbyeol"), _game_state.flags])
	_check(_game_state.day == 0 and _game_state.time_slot == 0 and not _game_state.has_appointment(), "날짜·시간대·약속도 처음으로")
	print("    카드: %s / %s" % [log["card_title"], log["card_text"].replace("\n", " ")])


## 규칙 파일에서 읽은 엔딩 표시 이름과 약속 없음 힌트.
func _ending_names() -> Dictionary:
	var rule: Dictionary = _ending_script.load_rules(_ending_script.RULES_PATH).get("eunbyeol", {})
	var names := {}
	for kind in rule.get("endings", {}):
		names[kind] = rule["endings"][kind]["name"]
	names["hint_no_appointment"] = rule.get("bad_hints", {}).get("no_appointment", "")
	return names


func _at_title() -> bool:
	return current_scene != null and current_scene.scene_file_path == TITLE_SCENE_PATH


# --- 입력 ---

func _press_enter() -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = "ui_accept"
		event.pressed = pressed
		Input.parse_input_event(event)


func _click(position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	root.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.position = position
		event.global_position = position
		root.push_input(event, true)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  ok   - " + message)
	else:
		_failures += 1
		printerr("  FAIL - " + message)


func _finish() -> void:
	await SaveSandbox.cleanup(self)
	Engine.time_scale = 1.0
	print("")
	if _failures == 0:
		print("PASS: %d개 검사 모두 통과" % _checks)
	else:
		printerr("FAIL: %d개 검사 중 %d개 실패" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
