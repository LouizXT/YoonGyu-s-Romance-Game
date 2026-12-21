extends SceneTree
## GameState(#52, 날짜·시간대 #53) 헤드리스 테스트.
##
## 실행: godot --headless --path . --script tests/test_game_state.gd
## 하나라도 실패하면 종료 코드 1로 끝난다.
##
## 단위 테스트는 autoload를 건드리지 않도록 GameState.gd로 새 인스턴스를 만들어 검사한다.
## 대본 테스트만 실제 GameState autoload와 DialogueManager를 쓴다.

const GameStateScript = preload("res://scripts/GameState.gd")
const TEST_DIALOGUE_PATH: String = "res://tests/test_game_state.dialogue"

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_affection()
	_test_flags()
	_test_signals()
	_test_reset()
	_test_dict_round_trip()
	_test_time()
	_test_time_dict()
	await _test_dialogue()

	print("")
	if _failures == 0:
		print("PASS: %d개 검사 모두 통과" % _checks)
	else:
		printerr("FAIL: %d개 검사 중 %d개 실패" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  ok   - " + message)
	else:
		_failures += 1
		printerr("  FAIL - " + message)


func _new_state() -> Node:
	var state: Node = GameStateScript.new()
	root.add_child(state)
	return state


func _test_affection() -> void:
	print("[호감도]")
	var gs: Node = _new_state()
	# 새 인스턴스는 _ready 에서 start_new_game() 을 불러 은별 시작 호감도 30 으로 시작한다 (#55)
	_check(gs.get_affection(GameStateScript.EUNBYEOL) == 30, "처음 은별 호감도는 시작 호감도 30")
	_check(gs.get_affection("eunwoo") == 0 and gs.get_affection("yunseo") == 0, "은우·윤서는 0에서 시작")
	gs.reset() # 아래 계산은 0 에서 시작한다
	_check(gs.get_affection(GameStateScript.EUNBYEOL) == 0, "reset 하면 시작 호감도도 비워짐")
	gs.add_affection(GameStateScript.EUNBYEOL, 5)
	_check(gs.get_affection("eunbyeol") == 5, "+5 하면 5")
	gs.add_affection("eunbyeol", -2)
	_check(gs.get_affection("eunbyeol") == 3, "-2 하면 3")
	gs.add_affection("eunbyeol", 500)
	_check(gs.get_affection("eunbyeol") == 100, "상한 100으로 제한")
	gs.add_affection("eunbyeol", -500)
	_check(gs.get_affection("eunbyeol") == 0, "하한 0으로 제한")
	gs.add_affection(GameStateScript.EUNWOO, 7)
	_check(gs.get_affection("eunwoo") == 7 and gs.get_affection("yunseo") == 0, "캐릭터별로 따로 저장")
	_check(GameStateScript.CHARACTER_IDS == ["eunbyeol", "eunwoo", "yunseo"], "공략 대상 id 목록(민아 제외)")
	gs.add_affection("side_character", 3)
	_check(gs.get_affection("side_character") == 3, "목록에 없는 id도 허용(경고만 남김)")
	gs.free()


func _test_flags() -> void:
	print("[플래그]")
	var gs: Node = _new_state()
	_check(not gs.has_flag("met_eunbyeol"), "처음엔 플래그 없음")
	_check(gs.get_flag("met_eunbyeol") == null, "기본값 없이 읽으면 null")
	_check(gs.get_flag("met_eunbyeol", false) == false, "기본값을 주면 기본값")
	gs.set_flag("met_eunbyeol", true)
	_check(gs.has_flag("met_eunbyeol"), "쓰고 나면 has_flag true")
	_check(gs.get_flag("met_eunbyeol", false) == true, "쓴 값을 읽음")
	gs.set_flag("route", "eunwoo")
	gs.set_flag("route", 3)
	_check(gs.get_flag("route") == 3, "다른 타입 값으로 덮어써도 에러 없음")
	gs.free()


func _test_signals() -> void:
	print("[시그널]")
	var gs: Node = _new_state()
	var affection_events: Array = []
	var flag_events: Array = []
	gs.affection_changed.connect(func(id, value): affection_events.append([id, value]))
	gs.flag_changed.connect(func(key, value): flag_events.append([key, value]))

	gs.add_affection("yunseo", 10)
	_check(affection_events == [["yunseo", 10]], "호감도가 바뀌면 affection_changed(id, 새 값)")
	gs.add_affection("yunseo", 0)
	_check(affection_events.size() == 1, "0을 더하면 시그널 없음")
	gs.add_affection("yunseo", 1000)
	gs.add_affection("yunseo", 1)
	_check(affection_events == [["yunseo", 10], ["yunseo", 100]], "상한에 막혀 그대로면 시그널 없음")

	gs.set_flag("a", 1)
	gs.set_flag("a", 1)
	gs.set_flag("a", 2)
	_check(flag_events == [["a", 1], ["a", 2]], "플래그 값이 바뀔 때만 flag_changed")
	gs.free()


func _test_reset() -> void:
	print("[reset]")
	var gs: Node = _new_state()
	gs.add_affection("eunbyeol", 30)
	gs.set_flag("x", true)
	gs.reset()
	_check(gs.get_affection("eunbyeol") == 0, "reset 후 호감도 0")
	_check(not gs.has_flag("x"), "reset 후 플래그 없음")
	gs.add_affection("eunbyeol", 50)
	gs.add_affection("eunwoo", 9)
	gs.set_flag("clue", true)
	gs.set_time(7, 0)
	gs.set_appointment("eunbyeol")
	gs.start_new_game()
	_check(gs.get_affection("eunbyeol") == 30 and gs.get_affection("eunwoo") == 0, "start_new_game 후 은별 30, 나머지 0 (#55)")
	_check(not gs.has_flag("clue") and gs.day == 0 and gs.time_slot == 0 and not gs.has_appointment(), "start_new_game 후 플래그·날짜·약속이 비워짐")
	_check(gs.get_week_start_affection("eunbyeol") == 30, "start_new_game 후 이번 주 시작 호감도도 30")
	gs.free()


func _test_dict_round_trip() -> void:
	print("[to_dict / from_dict]")
	var gs: Node = _new_state()
	gs.reset() # 시작 호감도 30 을 비우고 42 에서 시작 (#55)
	gs.add_affection("eunbyeol", 42)
	gs.add_affection("eunwoo", 7)
	gs.set_flag("met_eunbyeol", true)
	gs.set_flag("items", ["편지"])

	var data: Dictionary = gs.to_dict()
	var other: Node = _new_state()
	other.from_dict(data)
	_check(other.get_affection("eunbyeol") == 42 and other.get_affection("eunwoo") == 7, "호감도 왕복")
	_check(other.get_flag("met_eunbyeol") == true and other.get_flag("items") == ["편지"], "플래그 왕복")
	_check(other.to_dict() == data, "to_dict 결과가 같음")

	data["affection"]["eunbyeol"] = 0
	data["flags"]["items"].append("반지")
	_check(gs.get_affection("eunbyeol") == 42 and gs.get_flag("items") == ["편지"], "to_dict 결과를 고쳐도 원본은 그대로")
	_check(other.get_affection("eunbyeol") == 42 and other.get_flag("items") == ["편지"], "from_dict는 넘긴 데이터를 복사해서 씀")

	other.from_dict({"affection": {"eunbyeol": 999, "yunseo": -5}})
	_check(other.get_affection("eunbyeol") == 100 and other.get_affection("yunseo") == 0, "from_dict가 호감도를 0~100으로 다시 제한")
	_check(other.get_affection("eunwoo") == 0 and not other.has_flag("met_eunbyeol"), "from_dict는 기존 상태를 덮어씀")
	gs.free()
	other.free()


func _test_time() -> void:
	print("[날짜·시간대 (#53)]")
	var gs: Node = _new_state()
	var events: Array = []
	gs.time_changed.connect(func(day, time_slot): events.append([day, time_slot]))
	_check(gs.day == 0 and gs.time_slot == 0, "처음은 첫 주 월요일 등교 (day 0, time_slot 0)")
	_check(gs.get_weekday_name() == "월" and gs.get_time_slot_name() == "등교", "표시 이름 월 / 등교")
	_check(gs.get_weekday_id() == "mon" and gs.get_time_slot_id() == "arrive", "일정 데이터 키 mon / arrive")
	_check(GameStateScript.TIME_SLOT_NAMES == ["등교", "수업", "점심", "방과후", "하교"], "시간대 순서 등교 → 수업 → 점심 → 방과후 → 하교")

	var names: Array = []
	for i in 4:
		gs.advance_time_slot()
		names.append(gs.get_time_slot_name())
	_check(names == ["수업", "점심", "방과후", "하교"], "advance_time_slot 으로 하루 시간대가 차례로 넘어감")
	_check(gs.is_last_time_slot(), "하교가 마지막 시간대")
	gs.advance_time_slot()
	_check(gs.day == 1 and gs.time_slot == 0 and gs.get_weekday_name() == "화", "하교 다음은 다음 날(화) 등교")
	_check(events.size() == 5 and events.back() == [1, 0], "바뀔 때마다 time_changed(day, time_slot)")

	gs.set_time(4, 4)
	_check(gs.get_weekday_name() == "금" and gs.get_time_slot_name() == "하교", "set_time(4, 4) 은 금요일 하교")
	gs.set_time(4, 4)
	_check(events.size() == 6, "같은 시간으로 set_time 하면 시그널 없음")
	gs.set_time(7, 99)
	_check(gs.get_weekday_name() == "월" and gs.time_slot == 4, "day 7 은 둘째 주 월요일, 시간대는 범위 안으로 제한")
	gs.set_time(-3, -1)
	_check(gs.day == 0 and gs.time_slot == 0, "음수는 0으로 제한")

	gs.set_time(2, 3)
	events.clear()
	gs.reset()
	_check(gs.day == 0 and gs.time_slot == 0, "reset 후 월요일 등교")
	_check(events.is_empty(), "reset 은 시그널을 내지 않음")
	gs.free()


func _test_time_dict() -> void:
	print("[날짜·시간대 to_dict / from_dict (#53)]")
	var gs: Node = _new_state()
	gs.set_time(3, 2)
	var data: Dictionary = gs.to_dict()
	_check(data.get("day") == 3 and data.get("time_slot") == 2, "to_dict 에 day / time_slot 포함")
	var other: Node = _new_state()
	other.from_dict(data)
	_check(other.day == 3 and other.time_slot == 2, "날짜·시간대 왕복")
	other.from_dict({"affection": {"eunbyeol": 10}})
	_check(other.day == 0 and other.time_slot == 0 and other.get_affection("eunbyeol") == 10, "날짜가 없는 예전 데이터는 월요일 등교로 읽음")
	other.from_dict({"day": -5, "time_slot": 42})
	_check(other.day == 0 and other.time_slot == 4, "from_dict 가 날짜·시간대를 범위 안으로 제한")
	gs.free()
	other.free()


func _test_dialogue() -> void:
	print("[대본에서 do / if]")
	var game_state: Node = root.get_node_or_null("GameState")
	var dialogue_manager: Node = root.get_node_or_null("DialogueManager")
	_check(game_state != null, "GameState autoload가 등록되어 있음")
	_check(dialogue_manager != null, "DialogueManager autoload가 있음")
	if game_state == null or dialogue_manager == null:
		return
	var resource: Resource = load(TEST_DIALOGUE_PATH)
	_check(resource != null, "테스트 대본을 불러옴")
	if resource == null:
		return

	game_state.reset()
	var line = await dialogue_manager.get_next_dialogue_line(resource, "start")
	_check(game_state.get_affection("eunbyeol") == 5, "do GameState.add_affection(\"eunbyeol\", 5) 실행됨")
	_check(line != null and line.text == "처음 만남", "플래그가 없으면 else 분기")

	line = await dialogue_manager.get_next_dialogue_line(resource, line.next_id)
	_check(game_state.get_flag("met_eunbyeol") == true, "do GameState.set_flag(...) 실행됨")
	_check(line != null and line.text == "끝", "다음 대사로 진행")

	line = await dialogue_manager.get_next_dialogue_line(resource, "start")
	_check(game_state.get_affection("eunbyeol") == 10, "두 번째 실행에서 호감도 10")
	_check(line != null and line.text == "만난 적 있음", "플래그가 있으면 if 분기")
	game_state.reset()
