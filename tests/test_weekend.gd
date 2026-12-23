extends SceneTree
## 주말 최소판(#54) 헤드리스 테스트.
##
## 실행: godot --headless --path . --script tests/test_weekend.gd
## 하나라도 실패하면 종료 코드 1로 끝난다.
##
## 1. GameState 약속 규칙·주말 시간·약속 상태 단위 검사 (새 GameState 인스턴스)
## 2. 휴대폰 DM: 호감도 0/30/59/60/80 에서 금요일 밤 DM 을 실제로 재생해 약속 결과 확인
## 3. 주말 씬 자동 진행 (약속 있음): 금요일 밤 DM → 주말 4칸(첫 칸 데이트) → 일요일 밤 정리 → 다음 단계
## 4. 주말 씬 자동 진행 (약속 없음): 메뉴에 데이트가 한 번도 나오지 않는지 확인
##
## 자동 입력: 대사 넘기기와 포커스가 있는 버튼은 Enter(ui_accept), 나머지 버튼은 마우스 클릭.
## 호감도 기대값은 dialogue/weekend/*.dialogue 의 임시 수치를 따른다. 대본 수치를 바꾸면 여기도 바꾼다.

const SaveSandbox = preload("res://tests/save_sandbox.gd")
const GameStateScript = preload("res://scripts/GameState.gd")
const WEEKEND_SCENE_PATH: String = "res://scenes/weekend.tscn"
const PHONE_DM_SCENE_PATH: String = "res://scenes/phone_dm.tscn"
const DM_DIALOGUE_PATH: String = "res://dialogue/weekend/dm_eunbyeol.dialogue"
## 다음 단계 엔딩 판정 씬 (weekend.gd 의 NEXT_STAGE_SCENE_PATH, #55).
## 주말 스크립트를 preload 하면 autoload(GameState)가 등록되기 전에 컴파일돼 실패하므로 경로를 따로 적는다.
const NEXT_STAGE_SCENE_PATH: String = "res://scenes/ending.tscn"
const TIME_SCALE: float = 10.0
## 실제 시간 기준 제한 (한 번의 진행마다)
const TIMEOUT_MSEC: int = 120000

const DATE_LABEL: String = "은별과 데이트"
const PLAIN_LABELS: Array = ["집에서 공부", "범서·승호와 놀기"]

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 씬을 열면 자동 저장이 되므로, 플레이어의 실제 저장(user://saves) 대신 테스트 전용 폴더를 쓴다 (#79)
	SaveSandbox.use(self, "weekend")
	Engine.time_scale = TIME_SCALE
	_test_appointment_rule()
	_test_appointment_state()
	_test_weekend_time()
	var game_state: Node = root.get_node("GameState")
	for value in [0, 30, 59, 60, 80]:
		await _test_dm(game_state, value)
	await _test_dm_scroll()
	await _test_weekend_with_date(game_state)
	await _test_weekend_without_date(game_state)
	_finish()


# --- 1. GameState 단위 검사 ---

func _new_state() -> Node:
	var state: Node = GameStateScript.new()
	root.add_child(state)
	return state


func _test_appointment_rule() -> void:
	print("[약속 규칙 GameState.get_appointment_result]")
	var gs: Node = _new_state()
	var expected := {
		0: "no_reply", 29: "no_reply", 30: "refused", 59: "refused",
		60: "accepted", 80: "accepted", 100: "accepted",
	}
	for value in expected:
		gs.reset()
		gs.add_affection("eunbyeol", value)
		var result: String = gs.get_appointment_result("eunbyeol")
		_check(result == expected[value], "호감도 %d → %s (실제 %s)" % [value, expected[value], result])
	_check(GameStateScript.APPOINTMENT_MIN_AFFECTION == 60, "약속 성사 기준은 설계 문서 값 60")
	gs.free()


func _test_appointment_state() -> void:
	print("[약속 상태]")
	var gs: Node = _new_state()
	var events: Array = []
	gs.appointment_changed.connect(func(id, done): events.append([id, done]))
	_check(not gs.has_appointment() and not gs.has_pending_date(), "처음엔 약속 없음")
	gs.set_appointment("eunbyeol")
	_check(gs.has_appointment("eunbyeol") and gs.has_pending_date(), "set_appointment 후 약속 있음, 데이트 전")
	gs.set_appointment("eunbyeol")
	gs.mark_appointment_done()
	_check(gs.has_appointment("eunbyeol") and not gs.has_pending_date(), "mark_appointment_done 후 데이트 끝남")
	_check(events == [["eunbyeol", false], ["eunbyeol", true]], "바뀔 때만 appointment_changed (%s)" % [events])

	var data: Dictionary = gs.to_dict()
	var other: Node = _new_state()
	other.from_dict(data)
	_check(other.appointment == "eunbyeol" and other.appointment_done, "약속 상태 to_dict / from_dict 왕복")
	_check(other.to_dict() == data, "to_dict 결과가 같음")
	other.from_dict({"affection": {"eunbyeol": 10}})
	_check(not other.has_appointment(), "약속이 없는 예전 데이터는 약속 없음으로 읽음")

	gs.clear_appointment()
	_check(not gs.has_appointment() and events.back() == ["", false], "clear_appointment 후 약속 없음")
	gs.set_appointment("eunbyeol")
	gs.reset()
	_check(not gs.has_appointment(), "reset 후 약속 없음")
	gs.free()
	other.free()


func _test_weekend_time() -> void:
	print("[주말 시간대 / 이번 주 호감도 변화]")
	var gs: Node = _new_state()
	gs.set_time(5, 0)
	_check(gs.is_weekend() and gs.get_weekday_name() == "토" and gs.get_time_slot_name() == "오전", "day 5 시간대 0 은 토요일 오전")
	var names: Array = []
	for i in 3:
		gs.advance_time_slot()
		names.append("%s %s" % [gs.get_weekday_name(), gs.get_time_slot_name()])
	_check(names == ["토 오후", "토 밤", "일 오전"], "주말은 오전 → 오후 → 밤 → 다음 날 오전 (%s)" % [names])
	gs.set_time(6, 99)
	_check(gs.time_slot == 2 and gs.get_time_slot_id() == "night" and gs.is_last_time_slot(), "주말 시간대는 밤(2)까지로 제한")

	gs.reset()
	gs.add_affection("eunbyeol", 40)
	gs.set_time(7, 0)
	gs.add_affection("eunbyeol", 15)
	_check(gs.get_week_start_affection("eunbyeol") == 40 and gs.get_week_affection_change("eunbyeol") == 15, "월요일 등교에 이번 주 시작 호감도를 기록 (40 → 55, +15)")
	var other: Node = _new_state()
	other.from_dict(gs.to_dict())
	_check(other.get_week_affection_change("eunbyeol") == 15, "이번 주 시작 호감도 to_dict / from_dict 왕복")
	gs.free()
	other.free()


# --- 2. 휴대폰 DM ---

func _test_dm(game_state: Node, value: int) -> void:
	print("[금요일 밤 DM, 은별 호감도 %d]" % value)
	game_state.reset()
	game_state.add_affection("eunbyeol", value)
	var dm: Control = load(PHONE_DM_SCENE_PATH).instantiate()
	root.add_child(dm)
	await process_frame

	var state := {"replies": [], "typing": 0, "close": false, "finished": false}
	dm.replies_shown.connect(func(labels): state["replies"].append(labels))
	dm.typing_changed.connect(func(on): if on: state["typing"] += 1)
	dm.close_shown.connect(func(): state["close"] = true)
	dm.finished.connect(func(): state["finished"] = true)

	_check(dm.open(load(DM_DIALOGUE_PATH), "friday_appointment", "은별"), "DM 창이 열림")
	var answered := 0
	var start := Time.get_ticks_msec()
	while not state["finished"] and Time.get_ticks_msec() - start < TIMEOUT_MSEC:
		if state["replies"].size() > answered and dm.reply_buttons.size() > 0:
			answered += 1
			await process_frame
			# 호감도가 바뀌지 않는 답장(2번)을 골라, 결과가 처음 호감도로만 갈리는지 본다
			_click(dm.reply_buttons[1].get_global_rect().get_center())
		elif state["close"] and dm.close_button.visible:
			_press_enter()
		await create_timer(0.05, true, false, true).timeout
	_check(state["finished"], "DM 이 끝나고 창이 닫힘")

	var texts: String = " / ".join(dm.history.map(func(m): return "%s:%s" % [m[0], m[1]]))
	_check(dm.history.size() >= 2 and dm.history[0][0] == "mine" and dm.history[1][0] == "mine", "내가 먼저 약속을 거는 말풍선 2개")
	if value >= 60:
		_check(game_state.has_appointment("eunbyeol"), "약속 성사")
		_check(texts.contains("어디 갈지는 만나서 정하자"), "성사 대사가 나옴")
	else:
		_check(not game_state.has_appointment(), "약속 없음")
	if value >= 30:
		_check(state["typing"] > 0, "\"입력 중…\" 표시가 나옴 (%d번)" % state["typing"])
		_check(state["replies"].size() == 1 and state["replies"][0].size() == 3, "답장 버튼 3개 (%s)" % [state["replies"]])
	else:
		_check(state["typing"] == 0 and state["replies"].is_empty(), "입력 중 표시도 답장 버튼도 없음")
		_check(texts.contains("답이 오지 않는다"), "읽고 답 없음 안내문")
	if value >= 30 and value < 60:
		_check(texts.contains("이번 주말은 좀 바빠서"), "친구 단계 거절 대사")
	_check(game_state.get_affection("eunbyeol") == value, "호감도 변화 없는 답장이면 호감도 그대로 (%d)" % game_state.get_affection("eunbyeol"))
	print("    %s" % texts)
	dm.queue_free()
	await process_frame


## 말풍선이 쌓여 스크롤이 생겨도, 줄바꿈으로 높이가 늦게 정해져도 마지막 말풍선이 끝까지 보이는지 (#111)
func _test_dm_scroll() -> void:
	print("[DM 스크롤: 마지막 말풍선이 잘리지 않음]")
	var dm: Control = load(PHONE_DM_SCENE_PATH).instantiate()
	root.add_child(dm)
	await process_frame
	dm.visible = true
	dm.modulate.a = 1.0
	var long_text := "이건 줄바꿈이 여러 번 일어나도록 일부러 길게 쓴 말풍선이야. 높이가 늦게 정해져도 끝까지 보여야 해."
	for i in 8:
		dm._add_message("theirs" if i % 2 == 0 else "mine", long_text)
		await process_frame
	for i in 2:
		await process_frame
	var scroll: ScrollContainer = dm.scroll
	var last: Control = dm.messages.get_child(dm.messages.get_child_count() - 1)
	var bar: ScrollBar = scroll.get_v_scroll_bar()
	_check(bar.max_value > bar.page, "스크롤이 생길 만큼 말풍선이 쌓임 (%.0f > %.0f)" % [bar.max_value, bar.page])
	var view_bottom: float = scroll.get_global_rect().end.y
	var last_bottom: float = last.get_global_rect().end.y
	_check(last_bottom <= view_bottom + 1.0, "마지막 말풍선 아래쪽이 스크롤 영역 안에 있음 (%.0f <= %.0f)" % [last_bottom, view_bottom])
	dm.queue_free()
	await process_frame


# --- 3·4. 주말 씬 자동 진행 ---

## 주말 씬을 열고 끝까지 자동으로 진행한다. 기록을 담은 Dictionary 를 돌려준다.
## dm_reply: DM 답장 번호, slot_labels: 칸마다 고를 메뉴 문구, date_choices: 데이트 선택지 번호들
func _play_weekend(dm_reply: int, slot_labels: Array, date_choices: Array) -> Dictionary:
	var log := {"phases": [], "slots": [], "menus": [], "summary": "", "finished": false, "timed_out": false}
	# 첫 단계(금요일 밤 DM) 시그널을 놓치지 않도록 _ready 전에(트리에 들어올 때) 연결한다
	var on_added := func(node: Node):
		if node.scene_file_path == WEEKEND_SCENE_PATH and node.has_signal("phase_started"):
			node.phase_started.connect(func(phase): log["phases"].append(phase))
	node_added.connect(on_added)
	change_scene_to_file(WEEKEND_SCENE_PATH)
	await process_frame
	await process_frame
	node_added.disconnect(on_added)
	var weekend: Node = current_scene
	_check(weekend != null and weekend.scene_file_path == WEEKEND_SCENE_PATH and weekend.has_signal("weekend_finished"), "주말 씬이 열리고 스크립트가 붙어 있음")
	if weekend == null or not weekend.has_signal("weekend_finished"):
		log["timed_out"] = true
		return log
	_check(weekend.next_scene_path == NEXT_STAGE_SCENE_PATH, "다음 단계 씬 경로가 엔딩 판정 씬 (%s)" % weekend.next_scene_path)

	var pending := {"menu": false, "reply": false}
	weekend.slot_started.connect(func(day, time_slot): log["slots"].append([day, time_slot]))
	weekend.menu_shown.connect(func(labels):
		log["menus"].append(labels)
		pending["menu"] = true)
	weekend.summary_shown.connect(func(text): log["summary"] = text)
	weekend.weekend_finished.connect(func(): log["finished"] = true)
	var dm: Control = weekend.phone_dm
	dm.replies_shown.connect(func(_labels): pending["reply"] = true)

	var player: Control = weekend.dialogue_player
	var choice_index := 0
	var start := Time.get_ticks_msec()
	while not _arrived():
		if Time.get_ticks_msec() - start > TIMEOUT_MSEC:
			log["timed_out"] = true
			break
		if not log["finished"] and is_instance_valid(weekend):
			if dm.visible:
				if pending["reply"] and dm.reply_buttons.size() > 0:
					pending["reply"] = false
					await process_frame
					_click(dm.reply_buttons[dm_reply].get_global_rect().get_center())
				elif dm.close_button.visible:
					_press_enter()
			elif weekend.summary_panel.visible:
				if weekend.summary_panel.modulate.a >= 0.99:
					_press_enter()
			elif pending["menu"]:
				if weekend.action_menu.modulate.a >= 0.99:
					pending["menu"] = false
					var labels: Array = log["menus"].back()
					var want: String = slot_labels[log["menus"].size() - 1]
					var index := labels.find(want)
					if index < 0:
						_check(false, "메뉴에 '%s' 가 있음 (%s)" % [want, labels])
						index = 0
					if index == 0:
						_press_enter()
					else:
						_click(weekend.action_buttons[index].get_global_rect().get_center())
			elif player.is_choosing:
				if player.choice_container.modulate.a >= 0.99 and player.offered_responses.size() > 0:
					var pick: int = date_choices[choice_index] if choice_index < date_choices.size() else 0
					choice_index += 1
					_click(player.choice_buttons[pick].get_global_rect().get_center())
			elif player.is_active and not player.is_transitioning:
				_press_enter()
		await create_timer(0.05, true, false, true).timeout
	log["date_choices_made"] = choice_index
	return log


func _test_weekend_with_date(game_state: Node) -> void:
	print("[주말 자동 진행: 약속 있음]")
	game_state.reset()
	game_state.add_affection("eunbyeol", 40)
	game_state.start_week() # 이번 주 시작 호감도 40
	game_state.add_affection("eunbyeol", 22) # 평일에 오른 셈 → 62
	game_state.set_time(4, 4) # 금요일 하교 (평일 루프가 넘겨 주는 시점)

	# DM 답장 1번 "좋아! 기대된다" (+2) → 64
	# 데이트: 주말 봉사(+5) / 너랑 노는 생각(+3) / 다음에도 같이 오자(+3) → 점수 3, 성공(+15) → 90
	var log := await _play_weekend(0, [DATE_LABEL, "집에서 공부", "범서·승호와 놀기", "집에서 공부"], [0, 0, 0])
	_check(not log["timed_out"], "제한 시간 안에 끝까지 진행")
	_check(log["phases"] == ["friday_dm", "weekend_slots", "sunday_night"], "금요일 밤 DM → 주말 칸 → 일요일 밤 순서 (%s)" % [log["phases"]])
	_check(log["slots"] == [[5, 0], [5, 1], [6, 0], [6, 1]], "토 오전 / 토 오후 / 일 오전 / 일 오후 4칸 (%s)" % [log["slots"]])
	var menus: Array = log["menus"]
	_check(menus.size() == 4, "주말 칸 메뉴 4번")
	if menus.size() == 4:
		_check(menus[0] == [DATE_LABEL] + PLAIN_LABELS, "약속이 있으면 첫 칸 메뉴 맨 앞에 데이트 (%s)" % [menus[0]])
		_check(menus.slice(1).all(func(m): return m == PLAIN_LABELS), "데이트를 한 뒤 칸에는 데이트가 없음")
	_check(log["date_choices_made"] == 3, "데이트 선택지 3번 (장소 1 + 대화 2)")
	var final_affection: int = game_state.get_affection("eunbyeol")
	_check(final_affection == 90, "최종 은별 호감도 90 (실제 %d)" % final_affection)
	_check(game_state.get_flag("date_result_eunbyeol") == "success", "데이트 결과 success")
	_check(game_state.has_appointment("eunbyeol") and game_state.appointment_done, "약속한 데이트를 마침")
	var summary: String = log["summary"]
	_check(summary.contains("40 → 90") and summary.contains("(+50)"), "일요일 밤 정리에 이번 주 변화 40 → 90 (+50)")
	_check(summary.contains("성공"), "일요일 밤 정리에 데이트 결과가 반영됨")
	print("    정리 화면:\n      " + summary.replace("\n", "\n      "))
	_check_arrival(game_state, log)


func _test_weekend_without_date(game_state: Node) -> void:
	print("[주말 자동 진행: 약속 없음 (호감도 30)]")
	game_state.reset()
	game_state.add_affection("eunbyeol", 30)
	game_state.start_week()
	game_state.set_time(4, 4)

	# DM 답장 2번 "무슨 일 있어?" (0)
	var log := await _play_weekend(1, ["집에서 공부", "범서·승호와 놀기", "집에서 공부", "범서·승호와 놀기"], [])
	_check(not log["timed_out"], "제한 시간 안에 끝까지 진행")
	_check(not game_state.has_appointment(), "약속 없음 (친구 단계 거절)")
	var menus: Array = log["menus"]
	_check(menus.size() == 4 and menus.all(func(m): return m == PLAIN_LABELS), "약속이 없으면 4칸 모두 메뉴에 데이트가 없음 (%s)" % [menus])
	_check(log["date_choices_made"] == 0, "데이트 장면이 재생되지 않음")
	_check(game_state.get_affection("eunbyeol") == 30, "호감도 그대로 30")
	var summary: String = log["summary"]
	_check(summary.contains("30 → 30") and summary.contains("(+0)") and summary.contains("약속 없음"), "일요일 밤 정리: 30 → 30 (+0), 약속 없음")
	_check_arrival(game_state, log)


func _check_arrival(game_state: Node, log: Dictionary) -> void:
	_check(log["finished"], "weekend_finished 시그널이 나옴")
	_check(game_state.day == 6 and game_state.time_slot == 2, "GameState 가 일요일 밤에서 멈춤 (day %d, time_slot %d)" % [game_state.day, game_state.time_slot])
	var arrived_path: String = current_scene.scene_file_path if current_scene else "(없음)"
	_check(_arrived(), "다음 단계 엔딩 판정 씬에 도착: %s" % arrived_path)
	if _arrived():
		_check(current_scene.has_signal("ending_decided"), "엔딩 판정 씬 스크립트가 붙어 있음")


func _arrived() -> bool:
	return current_scene != null and current_scene.scene_file_path == NEXT_STAGE_SCENE_PATH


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
