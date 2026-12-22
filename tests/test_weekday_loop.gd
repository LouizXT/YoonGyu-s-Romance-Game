extends SceneTree
## 평일 루프(#53) 헤드리스 통합 테스트.
##
## 실행: godot --headless --path . --script tests/test_weekday_loop.gd
## 하나라도 실패하면 종료 코드 1로 끝난다.
##
## scenes/weekday_loop.tscn 을 실제로 열고 자동 입력으로 월요일 등교부터 금요일 하교까지 돌린다.
##   - 대사 넘기기: 키보드 Enter (ui_accept)
##   - 행동 메뉴: CHOICES 의 번호가 0 이면 Enter(첫 버튼에 포커스가 있다), 아니면 그 버튼을 마우스로 클릭
## 시간대 순서, 메뉴가 나오는 시간대, 시간대마다 바뀐 은별 호감도, 최종 호감도, 도착 씬을 확인한다.
## 호감도 기대값은 dialogue/weekday/*.dialogue 의 임시 수치를 따른다. 대본 수치를 바꾸면 여기도 바꾼다.

const SaveSandbox = preload("res://tests/save_sandbox.gd")
const LOOP_SCENE_PATH: String = "res://scenes/weekday_loop.tscn"
## 주말 단계 씬 (weekday_loop.gd 의 WEEKEND_SCENE_PATH, #54).
## 루프 스크립트를 preload 하면 autoload(GameState)가 등록되기 전에 컴파일돼 실패하므로 경로를 따로 적는다.
const WEEKEND_SCENE_PATH: String = "res://scenes/weekend.tscn"
## 빨리 돌리기 위한 배속 (트윈·타이머에 모두 적용)
const TIME_SCALE: float = 10.0
## 실제 시간 기준 제한. 넘으면 실패로 끝낸다.
const TIMEOUT_MSEC: int = 180000

## "요일번호:시간대번호" → 고를 행동 번호
const CHOICES: Dictionary = {
	"0:2": 0, # 월 점심: 은별과 같이 점심 (+3)
	"0:3": 0, # 월 방과후: 은별과 도서관 (+5)
	"1:2": 1, # 화 점심: 범서·승호와 매점 (0)
	"1:3": 1, # 화 방과후: 은별에게 장난 (-2)
	"2:2": 2, # 수 점심: 낮잠 (0)
	"2:3": 0, # 수 방과후: 은별과 도서관 (+5)
	"3:3": 2, # 목 방과후: 곧장 집 (0)
	"4:2": 0, # 금 점심: 은별과 같이 점심 (+3)
	"4:3": 0, # 금 방과후: 은별과 도서관 (+5)
}
## 시간대마다 바뀌어야 하는 은별 호감도. 여기 없는 시간대는 0.
const EXPECTED_DELTAS: Dictionary = {
	"0:2": 3, "0:3": 5,
	"1:3": -2,
	"2:1": 2, # 수 수업 고정 이벤트 (+2)
	"2:3": 5,
	"3:2": 3, # 목 점심 고정 이벤트 (+3)
	"4:2": 3, "4:3": 5,
}
## 시작 호감도 30 (GameState.INITIAL_AFFECTION, #55) + 평일 변화 24
const START_AFFECTION: int = 30
const EXPECTED_FINAL_AFFECTION: int = 54

var _failures: int = 0
var _checks: int = 0

var _loop: Node
var _slots: Array = [] # [day, time_slot, kind]
var _affection_at_slot_start: Array = []
var _deltas: Dictionary = {}
var _menus: Array = [] # [key, labels]
var _pending_menu_key: String = ""
var _week_finished: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 씬을 열면 자동 저장이 되므로, 플레이어의 실제 저장(user://saves) 대신 테스트 전용 폴더를 쓴다 (#79)
	SaveSandbox.use(self, "weekday_loop")
	var game_state: Node = root.get_node("GameState")
	# 타이틀의 게임 시작과 같은 새 게임 상태: 은별 시작 호감도 30 (#55)
	game_state.start_new_game()
	_check(game_state.get_affection("eunbyeol") == START_AFFECTION, "새 게임의 은별 시작 호감도 %d" % START_AFFECTION)
	Engine.time_scale = TIME_SCALE

	change_scene_to_file(LOOP_SCENE_PATH)
	await process_frame
	await process_frame
	_loop = current_scene
	_check(_loop != null and _loop.scene_file_path == LOOP_SCENE_PATH, "평일 루프 씬이 열림")
	# 스크립트가 컴파일되지 않으면 시그널이 없다. 멈추지 않고 실패로 끝낸다
	_check(_loop != null and _loop.has_signal("slot_started"), "평일 루프 스크립트가 붙어 있음")
	if _loop == null or not _loop.has_signal("slot_started"):
		_finish()
		return
	_check(_loop.next_scene_path == WEEKEND_SCENE_PATH, "주말 단계로 넘길 씬 경로가 주말 씬 (%s)" % _loop.next_scene_path)
	_loop.slot_started.connect(_on_slot_started)
	_loop.menu_shown.connect(_on_menu_shown)
	_loop.week_finished.connect(_on_week_finished)

	var start_time := Time.get_ticks_msec()
	var timed_out := false
	while not _arrived():
		if Time.get_ticks_msec() - start_time > TIMEOUT_MSEC:
			timed_out = true
			break
		if not _week_finished and is_instance_valid(_loop):
			_drive_input()
		await create_timer(0.05, true, false, true).timeout
	_check(not timed_out, "제한 시간 안에 끝까지 진행")
	_check_results(game_state)
	_finish()


func _arrived() -> bool:
	return current_scene != null and current_scene.scene_file_path == WEEKEND_SCENE_PATH


## 지금 화면 상태에 맞는 입력 하나를 넣는다.
func _drive_input() -> void:
	if _pending_menu_key != "":
		var buttons: Array = _loop.action_buttons
		# 메뉴가 다 올라온 뒤에 고른다
		if _loop.action_menu.modulate.a < 0.99:
			return
		var index: int = CHOICES.get(_pending_menu_key, 0)
		_pending_menu_key = ""
		if index == 0:
			_press_enter()
		else:
			_click(buttons[index].get_global_rect().get_center())
		return
	if _loop.action_menu.visible:
		return
	var player: Control = _loop.dialogue_player
	if player.is_active and not player.is_transitioning:
		_press_enter()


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


func _key(day: int, time_slot: int) -> String:
	return "%d:%d" % [day, time_slot]


func _on_slot_started(day: int, time_slot: int, kind: String) -> void:
	var game_state: Node = root.get_node("GameState")
	_record_delta(game_state.get_affection("eunbyeol"))
	_slots.append([day, time_slot, kind])
	_affection_at_slot_start.append(game_state.get_affection("eunbyeol"))
	print("  · %s요일 %s (%s) 은별 %d" % [game_state.get_weekday_name(), game_state.get_time_slot_name(), kind, game_state.get_affection("eunbyeol")])


## 바로 앞 시간대에서 바뀐 호감도를 기록한다.
func _record_delta(now: int) -> void:
	if _slots.is_empty():
		return
	var last: Array = _slots.back()
	_deltas[_key(last[0], last[1])] = now - int(_affection_at_slot_start.back())


func _on_menu_shown(labels: Array) -> void:
	var game_state: Node = root.get_node("GameState")
	_pending_menu_key = _key(game_state.day, game_state.time_slot)
	_menus.append([_pending_menu_key, labels])


func _on_week_finished() -> void:
	_week_finished = true
	_record_delta(root.get_node("GameState").get_affection("eunbyeol"))


func _check_results(game_state: Node) -> void:
	print("[시간대 순서]")
	var expected_slots: Array = []
	for day in 5:
		for time_slot in 5:
			expected_slots.append([day, time_slot])
	var actual_slots: Array = _slots.map(func(s): return [s[0], s[1]])
	_check(actual_slots == expected_slots, "월 등교 → … → 금 하교 25개 시간대가 순서대로 진행 (실제 %d개)" % actual_slots.size())

	print("[메뉴 / 고정 이벤트]")
	var action_keys: Array = CHOICES.keys()
	var wrong_kind: Array = []
	for s in _slots:
		var expected_kind := "actions" if action_keys.has(_key(s[0], s[1])) else "event"
		if s[2] != expected_kind:
			wrong_kind.append(_key(s[0], s[1]))
	_check(wrong_kind.is_empty(), "자유 시간대에만 메뉴, 나머지는 고정 이벤트 (틀린 시간대: %s)" % [wrong_kind])
	var menu_keys: Array = _menus.map(func(m): return m[0])
	_check(menu_keys == action_keys, "행동 메뉴가 9번 나옴 (%s)" % [menu_keys])
	_check(not _menus.is_empty() and _menus[0][1] == ["은별과 같이 점심 먹기", "범서·승호와 매점 가기", "엎드려 낮잠 자기"], "점심 메뉴 문구가 일정 데이터와 같음")

	print("[호감도]")
	var wrong_delta: Array = []
	for s in _slots:
		var key := _key(s[0], s[1])
		if int(_deltas.get(key, 0)) != int(EXPECTED_DELTAS.get(key, 0)):
			wrong_delta.append("%s: %d (기대 %d)" % [key, _deltas.get(key, 0), EXPECTED_DELTAS.get(key, 0)])
	_check(wrong_delta.is_empty(), "시간대마다 은별 호감도가 대본대로 바뀜 %s" % [wrong_delta])
	var final_affection: int = game_state.get_affection("eunbyeol")
	_check(final_affection == EXPECTED_FINAL_AFFECTION, "최종 은별 호감도 %d (기대 %d)" % [final_affection, EXPECTED_FINAL_AFFECTION])
	_check(game_state.get_flag("weekday_loop_started") == true, "고정 이벤트 대본의 set_flag 실행됨")

	print("[도착 지점]")
	_check(_week_finished, "week_finished 시그널이 나옴")
	_check(game_state.day == 4 and game_state.time_slot == 4, "GameState 가 금요일 하교에서 멈춤 (day %d, time_slot %d)" % [game_state.day, game_state.time_slot])
	var arrived_path: String = current_scene.scene_file_path if current_scene else "(없음)"
	_check(_arrived(), "주말 단계 씬에 도착: %s" % arrived_path)
	if _arrived():
		_check(current_scene.has_signal("weekend_finished"), "주말 씬 스크립트가 붙어 있음")
	print("")
	print("결과: 최종 은별 호감도 %d, 도착 %s" % [final_affection, arrived_path])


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
