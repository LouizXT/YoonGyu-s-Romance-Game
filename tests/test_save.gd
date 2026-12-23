extends SceneTree
## 세이브·로드(#79) 헤드리스 테스트.
##
## 실행: godot --headless --path . --script tests/test_save.gd
## 하나라도 실패하면 종료 코드 1로 끝난다.
##
## 1. 파일 형식: 왕복(타입 유지), 체크포인트 깊은 복사, 덮어쓰기, 자동 칸 직접 저장 금지
## 2. 거부: 깨진 파일·더 새로운 버전·없는 씬 등은 불러오지 않고 GameState·씬·next_start_title 이 그대로
## 3. 실제 씬: 평일 시간대, 장면 도중 저장(호감도 중복 없음), 자동 저장 시점, 금요일 밤 DM, 주말 중간(DM 없음·activity_log 복원·
##    끝까지 진행한 결과가 저장 없이 한 것과 같음), 일요일 밤, 엔딩 결정적 순간, 본편 씬(10 의 choices 시작), 음악 볼륨, 페이드 중 불러오기
## 4. 메뉴: ESC 열고 닫기, 일시정지 중 진행 멈춤, 닫는 입력이 대사를 넘기지 않음, 확인 창, 저장·불러오기 화면, 타이틀
##
## 저장은 테스트 전용 폴더(user://test_saves_save)만 쓰고 끝나면 지운다. 플레이어의 user://saves 는 건드리지 않는다.
## GameState·SaveManager 를 쓰는 스크립트는 preload 하지 않고 root.get_node 로 찾는다 (autoload 등록 전 컴파일 실패 방지).
## 호감도 기대값은 대본(.dialogue)의 임시 수치를 따른다. 대본 수치를 바꾸면 여기도 바꾼다.

const SaveSandbox = preload("res://tests/save_sandbox.gd")
const TITLE_PATH: String = "res://scenes/title.tscn"
const LOOP_PATH: String = "res://scenes/weekday_loop.tscn"
const WEEKEND_PATH: String = "res://scenes/weekend.tscn"
const ENDING_PATH: String = "res://scenes/ending.tscn"
const SCENE4_PATH: String = "res://scenes/scene4.tscn"
const SCENE4_1_PATH: String = "res://scenes/scene4-1.tscn"
const SCENE5_PATH: String = "res://scenes/scene5.tscn"
const SCENE10_PATH: String = "res://scenes/scene10.tscn"
const TIME_SCALE: float = 10.0
const TIMEOUT_MSEC: int = 120000
const DATE_LABEL: String = "은별과 데이트"
const STUDY_LABEL: String = "집에서 공부"
const FRIENDS_LABEL: String = "범서·승호와 놀기"

var _failures: int = 0
var _checks: int = 0
var _gs: Node
var _sm: Node
var _pm: Node
var _snd: Node

# 자동 진행기 상태
var _plan: Array = []
var _menu_count: int = 0
var _stop_before_menu: int = -1
var _stopped_at_menu: bool = false
var _hold_summary: bool = false
var _dm_reply: int = 0
var _phases: Array = []
var _summaries: Array = []
var _menus_shown: int = 0
var _menu_log: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_gs = root.get_node("GameState")
	_sm = root.get_node("SaveManager")
	_pm = root.get_node("PauseMenu")
	_snd = root.get_node("SoundManager")
	SaveSandbox.use(self, "save")
	Engine.time_scale = TIME_SCALE
	node_added.connect(_on_node_added)

	_test_file_format()
	await _test_rejects()
	await _test_weekday()
	await _test_mid_scene_save()
	await _test_weekend_and_sunday()
	await _test_friday_dm()
	await _test_ending()
	await _test_story_scenes()
	await _test_audio()
	await _test_fade_then_load()
	await _test_menu()
	await _test_title()
	await _test_esc_during_fade()
	await _test_title_leaving()
	_finish()


# --- 1. 파일 형식 ---

func _new_state() -> void:
	_gs.start_new_game()
	_gs.set_flag("count", 3)
	_gs.set_flag("seen", true)
	_gs.set_flag("name", "은별")
	_gs.set_flag("ratio", 1.5)
	_gs.set_flag("neg", -2)
	_gs.set_flag("list", [1, "a", {"k": 2}])
	_gs.add_affection("eunbyeol", 12)
	_gs.set_time(1, 2)
	_gs.set_appointment("eunbyeol")


func _test_file_format() -> void:
	print("[저장 파일 왕복·체크포인트·덮어쓰기]")
	_sm.clear_checkpoint()
	_check(not _sm.has_checkpoint() and not _sm.save_to_slot("slot_1"), "체크포인트가 없으면 저장할 수 없음")
	_check(not _sm.slot_has_file("slot_1"), "저장할 수 없을 때 파일이 생기지 않음")

	_new_state()
	var original: Dictionary = _gs.to_dict()
	_sm.mark_checkpoint(LOOP_PATH, "화요일 점심", {}, "", false)
	_check(_sm.has_checkpoint(), "mark_checkpoint 후 체크포인트가 있음")
	_check(not _sm.slot_has_file("auto"), "auto_save 가 false 면 자동 저장 칸에 쓰지 않음")
	_check(_sm.save_to_slot("slot_1"), "slot_1 에 저장")
	_check(_sm.slot_has_file("slot_1"), "저장 파일이 생김")
	var temp_files := 0
	for file_name in DirAccess.get_files_at(_sm.save_dir):
		if file_name.ends_with(".tmp"):
			temp_files += 1
	_check(temp_files == 0, "임시 파일이 남지 않음")

	var read: Dictionary = _sm.read_slot("slot_1")
	_check(read["status"] == "ok", "읽으면 상태 ok (%s)" % read["status"])
	var state: Dictionary = read["checkpoint"]["state"]
	_check(state == original, "읽은 상태가 저장한 상태와 같음")
	_check(typeof(state["flags"]["count"]) == TYPE_INT and typeof(state["flags"]["seen"]) == TYPE_BOOL, "정수·불리언 플래그 타입이 유지됨")
	_check(typeof(state["flags"]["ratio"]) == TYPE_FLOAT and typeof(state["flags"]["neg"]) == TYPE_INT and state["flags"]["neg"] == -2, "실수·음수 플래그 타입이 유지됨")
	_check(state["flags"]["list"] == [1, "a", {"k": 2}] and typeof(state["flags"]["list"][0]) == TYPE_INT, "배열·중첩 값이 유지됨")
	_check(typeof(state["day"]) == TYPE_INT and typeof(state["affection"]["eunbyeol"]) == TYPE_INT, "날짜·호감도가 정수로 돌아옴")
	_check(state["appointment"] == "eunbyeol" and read["checkpoint"]["label"] == "화요일 점심", "약속과 위치 문구가 유지됨")

	# 깊은 복사: 체크포인트를 남긴 뒤 GameState 를 바꿔도 체크포인트는 그대로
	_gs.add_affection("eunbyeol", 20)
	_gs.set_flag("count", 99)
	_gs.flags["list"].append("later")
	_gs.set_time(3, 1)
	var cp: Dictionary = _sm.get_checkpoint()
	_check(cp["state"] == original, "이후 GameState 가 바뀌어도 체크포인트 상태는 그대로 (깊은 복사)")
	cp["state"]["affection"]["eunbyeol"] = 1
	_check(_sm.get_checkpoint()["state"] == original, "get_checkpoint 의 복사본을 고쳐도 원본은 그대로")
	_check(_sm.save_to_slot("slot_2"), "GameState 를 바꾼 뒤에 저장")
	_check(_sm.read_slot("slot_2")["checkpoint"]["state"] == original, "저장은 언제 하든 체크포인트의 상태를 씀")

	# 덮어쓰기
	_sm.mark_checkpoint(LOOP_PATH, "화요일 방과후", {}, "", false)
	_check(_sm.save_to_slot("slot_1"), "같은 칸에 덮어쓰기")
	_check(_sm.get_slot_info("slot_1")["label"] == "화요일 방과후" and _sm.get_slot_info("slot_2")["label"] == "화요일 점심", "덮어쓴 칸만 바뀌고 다른 칸은 그대로")
	_check(_sm.get_slot_info("slot_1")["affection"] == _gs.get_affection("eunbyeol") and _sm.get_slot_info("slot_1")["saved_at"] != "", "칸 정보에 호감도와 저장 시각")
	_check(_sm.get_slot_info("slot_3")["status"] == "empty", "저장하지 않은 칸은 empty")
	_check(not _sm.save_to_slot("auto") and not _sm.save_to_slot("slot_9"), "자동 칸·없는 칸에는 직접 저장할 수 없음")
	_check(_sm.has_any_save(), "저장이 있으면 has_any_save")
	_sm.clear_checkpoint()
	_check(not _sm.has_checkpoint(), "clear_checkpoint 후 체크포인트 없음")


# --- 2. 거부 ---

func _write_raw(slot: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(_sm.save_dir)
	var file := FileAccess.open(_sm.save_dir.path_join("%s.json" % slot), FileAccess.WRITE)
	file.store_string(text)
	file.close()


## 유효한 체크포인트를 mutator 로 고쳐 slot 에 쓴다.
func _write_variant(slot: String, version: int, mutator: Callable) -> void:
	var cp: Dictionary = {
		"scene": LOOP_PATH, "label": "테스트", "state": _gs.to_dict(), "progress": {}, "start_title": "", "music": "",
	}
	mutator.call(cp)
	_write_raw(slot, JSON.stringify({"version": version, "saved_at": "2026-01-01 00:00", "checkpoint": JSON.from_native(cp, false)}))


func _test_rejects() -> void:
	print("[깨진 파일·새 버전·없는 씬은 불러오지 않음]")
	_new_state()
	_sm.clear_checkpoint()
	var failed: Array = []
	_sm.load_failed.connect(func(slot, reason): failed.append([slot, reason]))

	var cases: Array = [
		["빈 파일", "broken", func(): _write_raw("slot_3", "")],
		["깨진 JSON", "broken", func(): _write_raw("slot_3", "{not json")],
		["JSON 배열", "broken", func(): _write_raw("slot_3", "[1, 2]")],
		["체크포인트 없음", "broken", func(): _write_raw("slot_3", "{\"version\": 1}")],
		["체크포인트가 변환 형식이 아님", "broken", func(): _write_raw("slot_3", "{\"version\": 1, \"checkpoint\": {\"a\": 1}}")],
		["버전이 문자열", "broken", func(): _write_raw("slot_3", "{\"version\": \"1\", \"checkpoint\": {}}")],
		["버전 0", "broken", func(): _write_variant("slot_3", 0, func(cp): pass)],
		["더 새로운 버전", "newer", func(): _write_variant("slot_3", 2, func(cp): pass)],
		["더 새로운 버전 + 알 수 없는 내용", "newer", func(): _write_raw("slot_3", "{\"version\": 99, \"checkpoint\": \"???\"}")],
		["scene 항목 없음", "broken", func(): _write_variant("slot_3", 1, func(cp): cp.erase("scene"))],
		["scripts 아래 경로", "broken", func(): _write_variant("slot_3", 1, func(cp): cp["scene"] = "res://scripts/GameState.gd")],
		["없는 씬", "broken", func(): _write_variant("slot_3", 1, func(cp): cp["scene"] = "res://scenes/nope.tscn")],
		["user:// 씬", "broken", func(): _write_variant("slot_3", 1, func(cp): cp["scene"] = "user://x.tscn")],
		[".. 가 들어간 씬 경로", "broken", func(): _write_variant("slot_3", 1, func(cp): cp["scene"] = "res://scenes/../scenes/title.tscn")],
		["날짜가 음수", "broken", func(): _write_variant("slot_3", 1, func(cp): cp["state"]["day"] = -1)],
		["시간대가 범위 밖", "broken", func(): _write_variant("slot_3", 1, func(cp): cp["state"]["time_slot"] = 9)],
		["flags 가 배열", "broken", func(): _write_variant("slot_3", 1, func(cp): cp["state"]["flags"] = [1])],
		["호감도 값이 문자열", "broken", func(): _write_variant("slot_3", 1, func(cp): cp["state"]["affection"] = {"eunbyeol": "x"})],
		["progress 의 phase 가 숫자", "broken", func(): _write_variant("slot_3", 1, func(cp): cp["progress"] = {"phase": 3})],
		["activity_log 형식 오류", "broken", func(): _write_variant("slot_3", 1, func(cp): cp["progress"] = {"phase": "slots", "activity_log": [["a"]]})],
		["음악 경로가 user://", "broken", func(): _write_variant("slot_3", 1, func(cp): cp["music"] = "user://x.mp3")],
		["start_title 이 숫자", "broken", func(): _write_variant("slot_3", 1, func(cp): cp["start_title"] = 5)],
	]
	var scene_before: Node = current_scene
	var all_ok := true
	for c in cases:
		_gs.add_affection("eunbyeol", 1) # 매번 다른 값으로, 불러오기가 건드리면 알아챈다
		var state_before: Dictionary = _gs.to_dict()
		_snd.next_start_title = "sentinel"
		c[2].call()
		var failed_before := failed.size()
		var result: bool = _sm.load_from_slot("slot_3")
		var info: Dictionary = _sm.get_slot_info("slot_3")
		var ok: bool = not result and info["status"] == c[1] and _gs.to_dict() == state_before and current_scene == scene_before \
			and _snd.next_start_title == "sentinel" and not paused and failed.size() == failed_before + 1 and not _snd.is_changing_scene()
		if not ok:
			all_ok = false
			printerr("    · 실패한 경우: %s (결과 %s, 상태 %s)" % [c[0], result, info["status"]])
		_check(ok, "%s: 불러오지 않고 상태·씬·next_start_title 이 그대로, 칸 상태 %s" % [c[0], c[1]])
	_check(all_ok, "모든 거부 경우를 통과")
	_snd.next_start_title = ""
	_check(failed.size() == cases.size(), "load_failed 시그널이 경우마다 한 번씩")
	# 깨진 칸에도 새로 저장할 수 있다
	_write_raw("slot_3", "{not json")
	_sm.mark_checkpoint(LOOP_PATH, "복구", {}, "", false)
	_check(_sm.save_to_slot("slot_3") and _sm.get_slot_info("slot_3")["status"] == "ok", "깨진 칸을 새 저장으로 덮어쓸 수 있음")
	_check(_sm.load_from_slot("slot_2"), "정상 칸(slot_2)은 불러와짐")
	await _wait_scene(LOOP_PATH)
	_sm.clear_checkpoint()
	_reset_dir()


# --- 3. 실제 씬 ---

func _test_weekday() -> void:
	print("[평일 시간대 저장·불러오기, 자동 저장 시점]")
	_gs.start_new_game()
	_gs.set_time(1, 2)
	_gs.add_affection("eunbyeol", 15)
	await _open_scene(LOOP_PATH)
	await _until(func(): return _sm.has_checkpoint() and _sm.get_checkpoint().get("label", "") == "화요일 점심")
	var cp: Dictionary = _sm.get_checkpoint()
	_check(cp.get("scene", "") == LOOP_PATH and cp.get("label", "") == "화요일 점심", "시간대가 시작될 때 체크포인트 (화요일 점심)")
	_check(not _sm.slot_has_file("auto"), "하루의 첫 시간대가 아니면 자동 저장하지 않음")
	var before: Dictionary = _gs.to_dict()
	_check(_sm.save_to_slot("slot_1"), "저장")
	_gs.add_affection("eunbyeol", 7)
	_gs.set_time(3, 0)
	var old_id := current_scene.get_instance_id()
	_check(_sm.load_from_slot("slot_1"), "불러오기")
	await _until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.scene_file_path == LOOP_PATH)
	_check(_gs.to_dict() == before, "불러온 GameState 가 저장할 때와 같음 (화요일 점심, 호감도 %d)" % _gs.get_affection("eunbyeol"))
	await _until(func(): return current_scene.action_menu.visible and current_scene.action_menu.modulate.a >= 0.99)
	_check(current_scene.action_menu.prompt_label.text.begins_with("화요일 점심"), "같은 시간대의 행동 메뉴로 이어짐 (%s)" % current_scene.action_menu.prompt_label.text)

	# 하루의 첫 시간대는 자동 저장
	_gs.start_new_game()
	_gs.set_time(2, 0)
	await _open_scene(LOOP_PATH)
	await _until(func(): return _sm.get_checkpoint().get("label", "") == "수요일 등교")
	_check(_sm.slot_has_file("auto"), "하루의 첫 시간대(등교)는 자동 저장")
	var auto: Dictionary = _sm.read_slot("auto")
	_check(auto["status"] == "ok" and auto["checkpoint"]["label"] == "수요일 등교" and auto["checkpoint"]["state"]["time_slot"] == 0, "자동 저장 칸의 내용 (수요일 등교)")
	_gs.set_time(2, 1)
	await _open_scene(LOOP_PATH)
	await _until(func(): return _sm.get_checkpoint().get("label", "") == "수요일 수업")
	_check(_sm.read_slot("auto")["checkpoint"]["label"] == "수요일 등교", "같은 날 다음 시간대는 자동 저장 칸을 바꾸지 않음")
	_gs.set_time(3, 0)
	await _open_scene(LOOP_PATH)
	await _until(func(): return _sm.get_checkpoint().get("label", "") == "목요일 등교")
	_check(_sm.read_slot("auto")["checkpoint"]["label"] == "목요일 등교", "날이 바뀌면 자동 저장이 갱신됨")
	_reset_dir()


func _test_mid_scene_save() -> void:
	print("[장면 도중 저장해도 호감도가 두 번 오르지 않음]")
	_gs.start_new_game() # 은별 30
	_gs.set_time(0, 2) # 월 점심: 은별과 같이 점심 (+3)
	_plan = [""]
	_menu_count = 0
	await _open_scene(LOOP_PATH)
	await _drive(func(): return _gs.get_affection("eunbyeol") == 33)
	_check(_gs.get_affection("eunbyeol") == 33, "점심 장면에서 호감도가 33 으로 오름")
	_check(_sm.save_to_slot("slot_2"), "호감도가 오른 직후(장면 도중)에 저장")
	_check(_sm.read_slot("slot_2")["checkpoint"]["state"]["affection"]["eunbyeol"] == 30, "저장된 호감도는 시간대 처음의 30")
	_check(_sm.get_slot_info("slot_2")["affection"] == 30, "저장 칸에 보이는 호감도도 30")
	var old_id := current_scene.get_instance_id()
	_check(_sm.load_from_slot("slot_2"), "불러오기")
	await _until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.scene_file_path == LOOP_PATH)
	_check(_gs.get_affection("eunbyeol") == 30 and _gs.day == 0 and _gs.time_slot == 2, "불러온 직후 호감도 30, 월요일 점심")
	_menu_count = 0
	await _drive(func(): return _sm.get_checkpoint().get("label", "") == "월요일 방과후")
	_check(_gs.get_affection("eunbyeol") == 33, "같은 장면을 다시 봐도 호감도는 33 (36 이 아님, 실제 %d)" % _gs.get_affection("eunbyeol"))
	_reset_dir()


## 주말 한 번 진행. 월요일 호감도 40, 평일에 22 올라 62 → DM +2 → 데이트(성사)
func _setup_weekend() -> void:
	_gs.start_new_game()
	_gs.affection["eunbyeol"] = 40
	_gs.start_week()
	_gs.add_affection("eunbyeol", 22)
	_gs.set_time(4, 4)
	_plan = [DATE_LABEL, STUDY_LABEL, FRIENDS_LABEL, STUDY_LABEL]
	_menu_count = 0
	_stop_before_menu = -1
	_stopped_at_menu = false
	_hold_summary = false
	_dm_reply = 0
	_phases = []
	_summaries = []
	_menus_shown = 0


func _test_weekend_and_sunday() -> void:
	print("[주말: 끝까지 진행(기준) / 일요일 밤 저장 / 3번째 칸에서 저장 후 불러오기]")
	# 기준: 저장 없이 끝까지. 일요일 밤 정리에서 3번째 칸이 아니라 정리 화면 저장도 함께 한다
	_setup_weekend()
	await _open_scene(WEEKEND_PATH)
	_hold_summary = true
	await _drive(func(): return current_scene != null and "summary_panel" in current_scene and current_scene.summary_panel.visible and current_scene.summary_panel.modulate.a >= 0.99)
	_check(_sm.get_checkpoint().get("label", "") == "일요일 밤 정리", "일요일 밤 정리 전 체크포인트 (%s)" % _sm.get_checkpoint().get("label", ""))
	_check(_sm.read_slot("auto")["checkpoint"]["label"] == "일요일 밤 정리", "일요일 밤 정리는 자동 저장")
	_check(_sm.save_to_slot("slot_3"), "일요일 밤 정리에서 저장")
	var baseline_summary: String = current_scene.summary_label.text
	_hold_summary = false
	await _drive(func(): return current_scene != null and current_scene.scene_file_path == ENDING_PATH)
	var baseline_state: Dictionary = _gs.to_dict()
	_check(baseline_state["affection"]["eunbyeol"] == 90 and baseline_summary.contains("성공"), "기준 진행: 최종 호감도 90, 정리 화면에 데이트 성공 (실제 %d)" % baseline_state["affection"]["eunbyeol"])

	# 일요일 밤 정리에서 불러오기
	_phases = []
	_menus_shown = 0
	_summaries = []
	var old_id := current_scene.get_instance_id()
	_check(_sm.load_from_slot("slot_3"), "일요일 밤 정리 저장을 불러옴")
	await _until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.scene_file_path == WEEKEND_PATH)
	_hold_summary = true
	await _drive(func(): return current_scene.summary_panel.visible and current_scene.summary_panel.modulate.a >= 0.99)
	_check(_phases == ["sunday_night"], "일요일 밤에서 이어짐: DM·주말 칸을 건너뜀 (%s)" % [_phases])
	_check(_menus_shown == 0, "주말 칸 메뉴가 다시 나오지 않음")
	_check(current_scene.summary_label.text == baseline_summary, "정리 화면에 앞에서 한 일이 모두 나옴 (기준과 같음)")
	_check(_gs.day == 6 and _gs.time_slot == 2, "GameState 가 일요일 밤")
	_hold_summary = false

	# 3번째 칸(일 오전)의 메뉴 앞에서 저장
	_reset_dir()
	_setup_weekend()
	_stop_before_menu = 2
	await _open_scene(WEEKEND_PATH)
	await _drive(func(): return _stopped_at_menu)
	var third_cp: Dictionary = _sm.get_checkpoint()
	_check(third_cp.get("label", "") == "일요일 오전" and third_cp["progress"].get("phase") == "slots" and third_cp["progress"].get("slot") == 2, "3번째 칸 체크포인트 (일요일 오전, 칸 번호 2)")
	_check(third_cp["progress"].get("activity_log", []).size() == 2, "체크포인트에 앞의 두 활동 기록이 들어 있음")
	_check(_sm.read_slot("auto")["checkpoint"]["label"] == "일요일 오전", "일요일 오전은 자동 저장")
	_check(_sm.save_to_slot("slot_1"), "3번째 칸에서 저장")
	var mid_state: Dictionary = _gs.to_dict()
	_gs.start_new_game() # 다른 상태로 엉망으로 만든 뒤 불러온다
	_phases = []
	_menus_shown = 0
	_summaries = []
	_plan = [FRIENDS_LABEL, STUDY_LABEL]
	_menu_count = 0
	_stop_before_menu = -1
	_stopped_at_menu = false
	old_id = current_scene.get_instance_id()
	_check(_sm.load_from_slot("slot_1"), "불러오기")
	await _until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.scene_file_path == WEEKEND_PATH)
	_check(_gs.to_dict() == mid_state, "불러온 GameState 가 저장할 때와 같음")
	var dm_history_empty: bool = current_scene.phone_dm.history.is_empty() and not current_scene.phone_dm.visible
	await _drive(func(): return current_scene != null and current_scene.scene_file_path == ENDING_PATH)
	_check(not _phases.has("friday_dm") and _phases == ["weekend_slots", "sunday_night"], "금요일 밤 DM 이 다시 나오지 않음 (%s)" % [_phases])
	_check(dm_history_empty, "DM 창이 열리지 않고 말풍선도 없음")
	_check(_menus_shown == 2, "남은 두 칸(일 오전·오후)의 메뉴만 나옴 (%d번)" % _menus_shown)
	_check(_summaries.size() == 1 and _summaries[0].contains(DATE_LABEL) and _summaries[0].contains(STUDY_LABEL) and _summaries[0].contains(FRIENDS_LABEL), "일요일 밤 정리에 앞에서 한 일(데이트·공부)과 뒤의 일이 모두 나옴")
	_check(_summaries.size() == 1 and _summaries[0] == baseline_summary, "정리 화면이 저장 없이 끝까지 한 것과 같음")
	_check(_gs.to_dict() == baseline_state, "끝까지 진행한 GameState 가 저장 없이 한 것과 같음 (호감도 %d)" % _gs.get_affection("eunbyeol"))
	if _gs.to_dict() != baseline_state:
		printerr("    · 기준: %s\n    · 실제: %s" % [baseline_state, _gs.to_dict()])
		printerr("    · 메뉴 기록: %s" % [_menu_log])
		printerr("    · 기준 정리:\n%s\n    · 실제 정리:\n%s" % [baseline_summary, _summaries])
	_reset_dir()


func _test_friday_dm() -> void:
	print("[금요일 밤 DM 저장·불러오기]")
	_setup_weekend()
	await _open_scene(WEEKEND_PATH)
	await _until(func(): return _sm.get_checkpoint().get("label", "") == "금요일 밤 DM")
	_check(_sm.read_slot("auto")["checkpoint"]["label"] == "금요일 밤 DM", "금요일 밤 DM 은 자동 저장")
	# DM 답장 1번(+2)이 반영될 때까지 진행한 뒤 저장
	await _drive(func(): return _gs.get_affection("eunbyeol") == 64)
	_check(_gs.get_affection("eunbyeol") == 64 and _gs.has_appointment("eunbyeol"), "DM 답장으로 호감도 64, 약속 성사")
	_check(_sm.save_to_slot("slot_2"), "DM 도중에 저장")
	_check(_sm.read_slot("slot_2")["checkpoint"]["state"]["affection"]["eunbyeol"] == 62, "저장된 것은 DM 전 호감도 62")
	_phases = []
	var old_id := current_scene.get_instance_id()
	_check(_sm.load_from_slot("slot_2"), "불러오기")
	await _until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.scene_file_path == WEEKEND_PATH)
	_check(_gs.get_affection("eunbyeol") == 62 and not _gs.has_appointment(), "불러온 직후 DM 전 상태 (호감도 62, 약속 없음)")
	_plan = [STUDY_LABEL, STUDY_LABEL, STUDY_LABEL, STUDY_LABEL]
	_menu_count = 0
	_stop_before_menu = 0
	_stopped_at_menu = false
	await _drive(func(): return _stopped_at_menu)
	_check(_phases == ["friday_dm", "weekend_slots"], "금요일 밤 DM 부터 다시 시작 (%s)" % [_phases])
	_check(_gs.get_affection("eunbyeol") == 64, "DM 을 다시 해도 호감도는 64 (66 이 아님, 실제 %d)" % _gs.get_affection("eunbyeol"))
	_reset_dir()


func _test_ending() -> void:
	print("[엔딩 결정적 순간 저장·불러오기]")
	_gs.start_new_game()
	_gs.affection["eunbyeol"] = 100
	_gs.set_time(6, 2)
	_phases = []
	await _open_scene(ENDING_PATH)
	await _until(func(): return _phases.has("moment"))
	var cp: Dictionary = _sm.get_checkpoint()
	_check(cp.get("scene", "") == ENDING_PATH and cp.get("label", "") == "엔딩 · 결정적 순간", "결정적 순간 전 체크포인트")
	_check(_sm.read_slot("auto")["status"] == "ok", "엔딩 결정적 순간은 자동 저장")
	_check(_sm.save_to_slot("slot_1"), "저장")
	_gs.add_affection("eunbyeol", -90)
	_phases = []
	var old_id := current_scene.get_instance_id()
	_check(_sm.load_from_slot("slot_1"), "불러오기")
	await _until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.scene_file_path == ENDING_PATH)
	await _until(func(): return _phases.has("moment"))
	_check(_phases == ["moment"] and _gs.get_affection("eunbyeol") == 100, "결정적 순간부터 다시 시작, 호감도 100")
	_check(current_scene.result == "", "판정은 아직 나지 않음")
	_reset_dir()


func _test_story_scenes() -> void:
	print("[본편 씬 저장·불러오기, next_start_title]")
	_gs.start_new_game()
	_snd.next_start_title = "choices"
	await _open_scene(SCENE10_PATH)
	await _until(func(): return _sm.get_checkpoint().get("scene", "") == SCENE10_PATH)
	var cp: Dictionary = _sm.get_checkpoint()
	_check(cp["scene"] == SCENE10_PATH and cp["label"] == "본편 10", "본편 씬 체크포인트: 씬 경로·위치 (%s, %s)" % [cp["scene"], cp["label"]])
	_check(cp["start_title"] == "choices", "10-2 에서 넘어온 시작 제목 choices 가 저장됨")
	_check(_snd.next_start_title == "", "시작 제목은 한 번 쓰면 비워짐")
	_check(_sm.read_slot("auto")["checkpoint"]["scene"] == SCENE10_PATH, "본편 씬은 매번 자동 저장")
	_check(_sm.save_to_slot("slot_1"), "저장")
	await _until(func(): return _player() != null and _player().is_choosing)
	_check(_player().is_choosing, "choices 부터 시작해 바로 선택지가 나옴")

	# 다른 씬의 저장을 불러올 때 남아 있던 next_start_title 이 새지 않는다
	await _open_scene(SCENE5_PATH)
	await _until(func(): return _sm.get_checkpoint().get("scene", "") == SCENE5_PATH)
	_check(_sm.save_to_slot("slot_2"), "Scene 5 저장")
	_snd.next_start_title = "choices"
	var old_id := current_scene.get_instance_id()
	_check(_sm.load_from_slot("slot_2"), "Scene 5 불러오기")
	_check(_snd.next_start_title == "start", "불러오기가 남아 있던 next_start_title 을 저장된 값으로 덮어씀 (%s)" % _snd.next_start_title)
	await _until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.scene_file_path == SCENE5_PATH)
	await _until(func(): return _player() != null and _player().is_active)
	_check(_player().is_active and not _player().is_choosing and _snd.next_start_title == "", "Scene 5 는 처음 대사부터 시작하고 next_start_title 이 비워짐")

	# 저장된 choices 시작을 불러오기
	old_id = current_scene.get_instance_id()
	_check(_sm.load_from_slot("slot_1"), "Scene 10 불러오기")
	await _until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.scene_file_path == SCENE10_PATH)
	await _until(func(): return _player() != null and _player().is_choosing)
	_check(_player().is_choosing and _snd.next_start_title == "", "불러온 Scene 10 도 choices 부터 시작")
	_reset_dir()


func _test_audio() -> void:
	print("[음악·볼륨: Scene 4 선택지 이후]")
	_gs.start_new_game()
	await _open_scene(SCENE5_PATH)
	await _until(func(): return _sm.get_checkpoint().get("scene", "") == SCENE5_PATH)
	_check(_sm.save_to_slot("slot_2"), "Scene 5 저장")
	await _open_scene(SCENE4_PATH)
	await _drive(func(): return _player() != null and _player().is_choosing)
	await _real(0.4) # choice_audio_fade 2초 (배속 10)
	_check(_snd.bgm_player.volume_db <= -70.0, "Scene 4 선택지에서 BGM 볼륨이 0 으로 줄어듦 (%.1f dB)" % _snd.bgm_player.volume_db)
	var old_id := current_scene.get_instance_id()
	_check(_sm.load_from_slot("slot_2"), "그 상태에서 다른 저장 불러오기")
	var default_db: float = linear_to_db(_snd.DEFAULT_BGM_VOLUME)
	_check(absf(_snd.bgm_player.volume_db - default_db) < 0.1, "불러온 직후 볼륨이 기본값 (%.1f dB)" % _snd.bgm_player.volume_db)
	await _until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.scene_file_path == SCENE5_PATH)
	await _real(0.3)
	_check(_snd.bgm_player.playing and absf(_snd.bgm_player.volume_db - default_db) < 0.1, "불러온 씬에서 음악이 기본 볼륨으로 나옴")

	# Scene 4-1 은 직전 씬이 줄여 둔 볼륨을 스스로 되살린다. 그 저장을 볼륨 0 상태에서 불러와도 들려야 한다
	_gs.start_new_game()
	await _open_scene(SCENE4_1_PATH)
	await _until(func(): return _sm.get_checkpoint().get("scene", "") == SCENE4_1_PATH)
	_check(_sm.save_to_slot("slot_3"), "Scene 4-1 저장")
	_snd.set_bgm_volume(0.0)
	_snd.next_start_title = ""
	old_id = current_scene.get_instance_id()
	_check(_sm.load_from_slot("slot_3"), "볼륨 0 상태에서 Scene 4-1 불러오기")
	await _until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.scene_file_path == SCENE4_1_PATH)
	await _real(0.3)
	_check(_snd.bgm_player.playing and absf(_snd.bgm_player.volume_db - default_db) < 0.1, "Scene 4-1 에서 음악이 기본 볼륨으로 들림 (%.1f dB)" % _snd.bgm_player.volume_db)
	var sfx_count := 0
	for child in _snd.get_children():
		if child is AudioStreamPlayer and child != _snd.bgm_player:
			sfx_count += 1
	_check(sfx_count == 0, "남은 효과음이 없음")
	_reset_dir()


func _test_fade_then_load() -> void:
	print("[씬 전환 페이드 중 불러오기]")
	_gs.start_new_game()
	_gs.set_time(1, 2)
	await _open_scene(LOOP_PATH)
	await _until(func(): return _sm.get_checkpoint().get("label", "") == "화요일 점심")
	_check(_sm.save_to_slot("slot_1"), "저장")
	var old_id := current_scene.get_instance_id()
	_snd.change_scene_with_fade(SCENE5_PATH)
	_check(_snd.is_changing_scene(), "페이드가 진행 중")
	_check(_sm.load_from_slot("slot_1"), "페이드 중에 불러오기")
	await _real(0.8) # 배속 10 이라 8초치 게임 시간
	_check(current_scene != null and current_scene.scene_file_path == LOOP_PATH and current_scene.get_instance_id() != old_id, "씬이 두 번 바뀌지 않고 불러온 씬(평일 루프)에 있음 (%s)" % [current_scene.scene_file_path if current_scene else "없음"])
	_check(_snd.color_rect.color.a == 0.0 and not _snd.is_changing_scene(), "화면이 검게 남지 않음")
	_reset_dir()


# --- 4. 메뉴 ---

func _press_cancel() -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = "ui_cancel"
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame


func _test_menu() -> void:
	print("[일시정지 메뉴]")
	_gs.start_new_game()
	_gs.set_time(0, 2)
	_plan = [""]
	_menu_count = 0
	_stop_before_menu = -1
	_stopped_at_menu = false
	await _open_scene(LOOP_PATH)
	await _until(func(): return _sm.has_checkpoint())
	var player: Control = _player()
	player.typing_speed = 20.0 # 메뉴를 여는 동안 타이핑이 끝나지 않게 아주 느리게
	await _drive(func(): return player.is_animating)
	_check(not _pm.is_open() and not paused, "처음엔 메뉴가 닫혀 있음")
	await _press_cancel()
	_check(_pm.get_state() == "main" and paused, "ESC 로 메뉴가 열리고 게임이 멈춤")
	var chars: int = player.text_label.visible_characters
	var line: Variant = player.current_line
	var affection: int = _gs.get_affection("eunbyeol")
	await _real(0.5)
	_check(player.text_label.visible_characters == chars and player.is_animating and player.current_line == line, "메뉴가 열린 동안 대사 진행이 멈춤 (%d글자)" % chars)
	await _press_cancel()
	_check(_pm.get_state() == "" and not paused, "ESC 로 메뉴가 닫히고 게임이 다시 진행됨")

	# 메뉴를 닫는 Enter·클릭이 뒤의 대사를 넘기지 않는다
	await _press_cancel()
	_check(_pm.get_state() == "main", "다시 열림")
	var resume_button: Button = _pm.resume_button
	_check(resume_button.has_focus(), "계속하기에 포커스")
	player = _player()
	var snapshot_line: Variant = player.current_line
	_press_enter()
	await process_frame
	_check(not paused and _pm.get_state() == "", "Enter 로 계속하기")
	_check(player.current_line == snapshot_line and player.text_label.visible_characters != -1, "Enter 로 닫은 입력이 대사를 넘기거나 타이핑을 건너뛰지 않음")
	await _press_cancel()
	snapshot_line = player.current_line
	var typing_before: bool = player.is_animating
	_click(_pm.resume_button.get_global_rect().get_center())
	await process_frame
	_check(not paused and _pm.get_state() == "", "클릭으로 계속하기")
	_check(player.current_line == snapshot_line and player.is_animating == typing_before and player.text_label.visible_characters != -1, "클릭으로 닫은 입력이 대사를 넘기거나 타이핑을 건너뛰지 않음")

	# 타이틀로: 확인 창에서 취소
	await _press_cancel()
	_click(_pm.title_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_pm.confirm_dialog.is_asking() and _pm.confirm_dialog.no_button.has_focus(), "타이틀로 → 확인 창, 기본 포커스는 취소")
	var scene_before: Node = current_scene
	_click(_pm.confirm_dialog.no_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(not _pm.confirm_dialog.is_asking() and _pm.get_state() == "main" and paused and current_scene == scene_before, "취소하면 메뉴로 돌아오고 씬은 그대로")

	# 저장하기: 빈 칸은 바로 저장, 쓴 칸은 확인
	_reset_dir()
	_click(_pm.save_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_pm.get_state() == "slots" and _pm.slots.mode == "save" and _pm.slots.row_buttons.size() == 4, "저장하기 → 저장 칸 화면 (4칸)")
	_check(_pm.slots.row_buttons["auto"].disabled and not _pm.slots.row_buttons["slot_1"].disabled, "자동 칸에는 직접 저장할 수 없음")
	_click(_pm.slots.row_buttons["slot_3"].get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_sm.slot_has_file("slot_3") and not _pm.confirm_dialog.is_asking(), "빈 칸은 확인 없이 저장")
	var saved_text := FileAccess.get_file_as_string(_sm.save_dir.path_join("slot_3.json"))
	await _real(0.1)
	_gs.add_affection("eunbyeol", 5)
	_click(_pm.slots.row_buttons["slot_3"].get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_pm.confirm_dialog.is_asking(), "이미 있는 칸에 저장하면 덮어쓰기 확인")
	var old_info: Dictionary = _sm.get_slot_info("slot_3")
	var message: String = _pm.confirm_dialog.message_label.text
	_check(message.contains(String(old_info["label"])) and message.contains("은별 호감도 30") and message.contains(String(old_info["saved_at"])), "덮어쓰기 확인 창에 저장된 위치·호감도·시각이 나옴 (%s)" % message.replace("\n", " / "))
	_check(_gs.get_affection("eunbyeol") == 35 and not message.contains("호감도 35"), "확인 창의 호감도는 지금 값이 아니라 저장된 값")
	_check_dialog_size("덮어쓰기(정상 칸)")
	_click(_pm.confirm_dialog.no_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(not _pm.confirm_dialog.is_asking() and FileAccess.get_file_as_string(_sm.save_dir.path_join("slot_3.json")) == saved_text, "덮어쓰기를 취소하면 파일이 그대로")
	# 손상된 칸·더 새로운 버전의 칸은 사유가 나온다
	for case in [["slot_2", "{not json", "불러올 수 없음 · 파일이 손상되었습니다"], ["slot_1", "{\"version\": 99, \"checkpoint\": \"???\"}", "불러올 수 없음 · 더 새로운 버전의 저장 파일입니다"]]:
		_write_raw(case[0], case[1])
		_pm.slots.refresh()
		await process_frame
		await process_frame # 새로 그린 칸이 자리 잡은 뒤에 누른다
		_click(_pm.slots.row_buttons[case[0]].get_global_rect().get_center())
		await process_frame
		await process_frame
		_check(_pm.confirm_dialog.is_asking() and _pm.confirm_dialog.message_label.text.contains(case[2]), "%s 칸 덮어쓰기 확인 창에 사유가 나옴" % case[0])
		_check_dialog_size("덮어쓰기(%s)" % case[0])
		_click(_pm.confirm_dialog.no_button.get_global_rect().get_center())
		await process_frame
		await process_frame
		_check(not _pm.confirm_dialog.is_asking() and FileAccess.get_file_as_string(_sm.save_dir.path_join("%s.json" % case[0])) == case[1], "%s 칸 덮어쓰기를 취소하면 파일이 그대로" % case[0])
	DirAccess.remove_absolute(_sm.save_dir.path_join("slot_1.json"))
	_pm.slots.refresh()
	_click(_pm.slots.row_buttons["slot_3"].get_global_rect().get_center())
	await process_frame
	await process_frame
	_click(_pm.confirm_dialog.yes_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_sm.read_slot("slot_3")["status"] == "ok" and _pm.slots.message_label.text == "저장했습니다", "덮어쓰기를 확인하면 저장됨")
	await _press_cancel()
	_check(_pm.get_state() == "main", "저장 칸 화면에서 ESC 는 메뉴로 돌아감")

	# 불러오기: 게임 도중이면 확인, 깨진 칸은 고를 수 없음
	_write_raw("slot_2", "{not json")
	_click(_pm.load_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_pm.slots.mode == "load" and _pm.slots.row_buttons["slot_2"].disabled and _pm.slots.row_buttons["slot_1"].disabled and not _pm.slots.row_buttons["slot_3"].disabled, "불러오기: 정상 칸만 고를 수 있고 빈 칸·깨진 칸은 비활성")
	var old_id := current_scene.get_instance_id()
	_click(_pm.slots.row_buttons["slot_3"].get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_pm.confirm_dialog.is_asking() and current_scene.get_instance_id() == old_id, "게임 도중 불러오기는 확인을 받음")
	_click(_pm.confirm_dialog.yes_button.get_global_rect().get_center())
	await _until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.scene_file_path == LOOP_PATH)
	_check(not paused and _pm.get_state() == "" and _gs.get_affection("eunbyeol") == 30, "확인하면 불러오고 게임이 다시 진행됨 (호감도 30)")

	# 타이틀로: 확인하면 타이틀, 체크포인트·메뉴 없음
	await _until(func(): return _sm.has_checkpoint() and not _snd.is_changing_scene()) # 불러온 뒤 페이드 인이 끝나야 ESC 가 열림
	_snd.set_bgm_volume(0.0)
	await _press_cancel()
	_click(_pm.title_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_click(_pm.confirm_dialog.yes_button.get_global_rect().get_center())
	await _until(func(): return current_scene != null and current_scene.scene_file_path == TITLE_PATH)
	_check(not paused and _pm.get_state() == "" and not _sm.has_checkpoint(), "타이틀로: 게임이 다시 돌고 체크포인트가 비워짐")
	_check(absf(_snd.bgm_player.volume_db - linear_to_db(_snd.DEFAULT_BGM_VOLUME)) < 0.1, "타이틀에서 음악이 기본 볼륨")
	_reset_dir()


func _test_title() -> void:
	print("[타이틀: 이어하기·새로 시작 확인]")
	await _open_scene(TITLE_PATH)
	await _real(0.2)
	await _press_cancel()
	_check(_pm.get_state() == "" and not paused, "타이틀에서는 ESC 로 메뉴가 열리지 않음")
	var title: Node = current_scene
	_check(title.continue_button.disabled, "저장이 없으면 이어하기가 비활성")

	# 자동 저장이 있으면 새로 시작할 때 확인
	_gs.start_new_game()
	_sm.mark_checkpoint(LOOP_PATH, "월요일 등교", {}, "", true)
	_sm.save_to_slot("slot_1")
	_sm.clear_checkpoint()
	await _open_scene(TITLE_PATH)
	await _real(0.2)
	title = current_scene
	_check(not title.continue_button.disabled, "저장이 있으면 이어하기가 켜짐")
	var start_button: Button = title.start_button
	_click(start_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_pm.confirm_dialog.is_asking(), "자동 저장이 있는데 게임 시작을 누르면 확인")
	_check_dialog_size("새 게임 확인")
	_click(_pm.confirm_dialog.no_button.get_global_rect().get_center())
	await _real(0.3)
	_check(not _pm.confirm_dialog.is_asking() and current_scene == title and not start_button.disabled, "취소하면 타이틀에 그대로 있음 (%s, %s, %s)" % [_pm.confirm_dialog.is_asking(), current_scene.scene_file_path if current_scene else "없음", start_button.disabled])

	# 이어하기 → 저장 칸 화면(불러오기). 불러오기는 확인 없이
	_click(title.continue_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_pm.get_state() == "slots" and _pm.slots.mode == "load" and not paused, "이어하기 → 저장 칸 화면, 게임은 멈추지 않음")
	await _press_cancel()
	_check(_pm.get_state() == "" and current_scene == title, "ESC 로 타이틀로 돌아옴")
	_click(title.continue_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	var old_id := current_scene.get_instance_id()
	_click(_pm.slots.row_buttons["slot_1"].get_global_rect().get_center())
	await _until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.scene_file_path == LOOP_PATH)
	_check(not _pm.confirm_dialog.is_asking() and _pm.get_state() == "", "타이틀에서 불러오기는 확인 없이 이어짐")
	_reset_dir()


func _test_esc_during_fade() -> void:
	print("[씬 전환 페이드 중 ESC]")
	_gs.start_new_game()
	_gs.set_time(1, 2)
	await _open_scene(LOOP_PATH)
	await _until(func(): return _sm.has_checkpoint())
	_snd.change_scene_with_fade(SCENE5_PATH)
	_check(_snd.is_changing_scene(), "페이드가 진행 중")
	await _press_cancel()
	_check(_pm.get_state() == "" and not paused, "페이드 중 ESC: 메뉴가 열리지 않고 게임이 멈추지 않음")
	await _until(func(): return current_scene != null and current_scene.scene_file_path == SCENE5_PATH and not _snd.is_changing_scene())
	await _until(func(): return _sm.get_checkpoint().get("scene", "") == SCENE5_PATH)
	await _press_cancel()
	_check(_pm.get_state() == "main" and paused, "페이드가 끝난 뒤 ESC: 메뉴가 열림")
	await _press_cancel()
	_reset_dir()


func _test_title_leaving() -> void:
	print("[타이틀을 떠나는 중 이어하기·뒤의 버튼]")
	_gs.start_new_game()
	_sm.mark_checkpoint(LOOP_PATH, "월요일 등교", {}, "", false)
	_sm.save_to_slot("slot_1")
	_sm.clear_checkpoint()
	# 게임 시작 직후 (1.5초 대기 중)
	await _open_scene(TITLE_PATH)
	await _real(0.2)
	var title: Node = current_scene
	_click(title.start_button.get_global_rect().get_center())
	await process_frame
	_check(title.start_button.disabled, "게임 시작을 누르면 시작 버튼이 잠김")
	_click(title.continue_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(not _pm.is_open(), "게임 시작 직후 이어하기를 눌러도 저장 칸 화면이 열리지 않음")
	await _wait_scene("res://scenes/scene1.tscn")
	await _real(0.3)
	_check(not _pm.is_open() and not paused, "다음 씬(scene1)에 도착했을 때도 닫혀 있음")
	# 제작진 직후
	await _open_scene(TITLE_PATH)
	await _real(0.2)
	title = current_scene
	_click(title.credits_button.get_global_rect().get_center())
	_click(title.continue_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(not _pm.is_open(), "제작진 직후 이어하기를 눌러도 저장 칸 화면이 열리지 않음")
	await _wait_scene("res://scenes/제작진.tscn")
	await _real(0.3)
	_check(not _pm.is_open() and not paused, "제작진 씬에 도착했을 때도 닫혀 있음")
	# 저장 칸 화면이 떠 있는 동안 뒤의 타이틀 버튼
	await _open_scene(TITLE_PATH)
	await _real(0.2)
	title = current_scene
	_click(title.continue_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_pm.get_state() == "slots", "이어하기로 저장 칸 화면이 열림")
	title.credits_button.pressed.emit()
	title.start_button.pressed.emit()
	await _real(0.3)
	_check(current_scene == title and not title.start_button.disabled and not title.credits_button.disabled, "저장 칸 화면이 떠 있는 동안 뒤의 시작·제작진 버튼이 동작하지 않음")
	await _press_cancel()
	# 새 게임 확인 창에서 취소하면 이어하기가 다시 동작
	_gs.start_new_game()
	_sm.mark_checkpoint(LOOP_PATH, "월요일 등교", {}, "", true)
	_sm.clear_checkpoint()
	await _open_scene(TITLE_PATH)
	await _real(0.2)
	title = current_scene
	_click(title.start_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_pm.confirm_dialog.is_asking(), "새 게임 확인 창이 뜸")
	title.continue_button.pressed.emit()
	await process_frame
	_check(not _pm.is_open(), "확인 창이 떠 있는 동안 이어하기가 동작하지 않음")
	_click(_pm.confirm_dialog.no_button.get_global_rect().get_center())
	await _real(0.2)
	title.continue_button.pressed.emit()
	await process_frame
	await process_frame
	_check(_pm.get_state() == "slots", "확인 창에서 취소한 뒤에는 이어하기가 동작함")
	await _press_cancel()
	_reset_dir()


## 확인 창 크기 (#100): 가로 760, 세로 280 이하, 화면 가운데, 문구가 자동 줄바꿈 없이 3줄.
func _check_dialog_size(label: String) -> void:
	var panel: Control = _pm.confirm_dialog.get_node("Panel")
	var rect: Rect2 = panel.get_global_rect()
	var screen: Vector2 = _pm.confirm_dialog.get_viewport_rect().size
	var lines: int = _pm.confirm_dialog.message_label.get_line_count()
	_check(is_equal_approx(rect.size.x, 760.0) and rect.size.y <= 280.0, "%s: 확인 창이 가로 760, 세로 280 이하 (%s)" % [label, rect.size])
	_check(rect.get_center().distance_to(screen / 2.0) < 1.0, "%s: 확인 창이 화면 가운데에 있음 (%s)" % [label, rect.get_center()])
	_check(lines == 3, "%s: 문구가 자동 줄바꿈 없이 3줄 (%d줄)" % [label, lines])


# --- 자동 진행·도구 ---

func _on_node_added(node: Node) -> void:
	# 첫 단계 시그널을 놓치지 않도록 트리에 들어올 때 연결한다 (_ready 전)
	if node.scene_file_path != "" and node.has_signal("phase_started"):
		node.phase_started.connect(func(phase): _phases.append(phase))
		if node.has_signal("menu_shown"):
			node.menu_shown.connect(func(_labels): _menus_shown += 1)
		if node.has_signal("summary_shown"):
			node.summary_shown.connect(func(text): _summaries.append(text))


func _reset_dir() -> void:
	SaveSandbox.clear(self)


func _real(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


## 조건이 참이 될 때까지 기다린다 (실제 시간 제한).
func _until(condition: Callable) -> bool:
	var start := Time.get_ticks_msec()
	while not condition.call():
		if Time.get_ticks_msec() - start > TIMEOUT_MSEC:
			_check(false, "제한 시간 안에 조건에 도달")
			return false
		await _real(0.05)
	return true


func _wait_scene(path: String) -> void:
	await _until(func(): return current_scene != null and current_scene.scene_file_path == path)


## path 씬을 새로 열고 열릴 때까지 기다린다.
func _open_scene(path: String) -> void:
	var old_id := current_scene.get_instance_id() if current_scene else 0
	change_scene_to_file(path)
	await _until(func(): return current_scene != null and current_scene.get_instance_id() != old_id and current_scene.scene_file_path == path)


## 조건이 참이 될 때까지 화면에 맞는 입력을 자동으로 넣으며 진행한다.
func _drive(until: Callable) -> void:
	var start := Time.get_ticks_msec()
	while not until.call():
		if Time.get_ticks_msec() - start > TIMEOUT_MSEC:
			_check(false, "자동 진행이 제한 시간 안에 조건에 도달")
			return
		_auto_step()
		await _real(0.05)


func _find_player(node: Node) -> Control:
	if "choice_buttons" in node and "is_choosing" in node:
		return node
	for child in node.get_children():
		var found := _find_player(child)
		if found:
			return found
	return null


func _player() -> Control:
	if current_scene == null:
		return null
	if "dialogue_player" in current_scene:
		return current_scene.dialogue_player
	return _find_player(current_scene)


func _auto_step() -> void:
	var scene := current_scene
	if scene == null or _pm.is_open() or _snd.is_changing_scene():
		return
	if "phone_dm" in scene and scene.phone_dm.visible:
		var dm: Control = scene.phone_dm
		if dm.reply_buttons.size() > 0 and not dm.reply_buttons[0].disabled and dm.modulate.a >= 0.99:
			# DM 은 말풍선이 쌓이며 스크롤·배치가 움직여 클릭이 이웃 버튼에 맞을 수 있다. 포커스가 있는 첫 답장은 Enter 로 고른다
			if _dm_reply == 0 and dm.reply_buttons[0].has_focus():
				_press_enter()
			else:
				_click(dm.reply_buttons[_dm_reply].get_global_rect().get_center())
		elif dm.close_button.visible:
			_press_enter()
		return
	if "summary_panel" in scene and scene.summary_panel.visible:
		if scene.summary_panel.modulate.a >= 0.99 and not _hold_summary:
			_press_enter()
		return
	if "action_menu" in scene and scene.action_menu.visible:
		var buttons: Array = scene.action_buttons
		if scene.action_menu.modulate.a >= 0.99 and buttons.size() > 0 and not buttons[0].disabled:
			if _menu_count == _stop_before_menu:
				_stopped_at_menu = true
				return
			var index := 0
			if _menu_count < _plan.size() and _plan[_menu_count] != "":
				index = buttons.map(func(b): return b.text).find(_plan[_menu_count])
				if index < 0:
					_check(false, "메뉴에 '%s' 가 있음 (%s)" % [_plan[_menu_count], buttons.map(func(b): return b.text)])
					index = 0
			_menu_log.append([_menu_count, _gs.get_affection("eunbyeol"), buttons.map(func(b): return b.text)[index]])
			_menu_count += 1
			if index == 0:
				_press_enter()
			else:
				_click(buttons[index].get_global_rect().get_center())
		return
	var player := _player()
	if player == null:
		return
	if player.is_choosing:
		if player.choice_container.modulate.a >= 0.99 and player.offered_responses.size() > 0:
			_click(player.choice_buttons[0].get_global_rect().get_center())
	elif player.is_active and not player.is_transitioning:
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


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  ok   - " + message)
	else:
		_failures += 1
		printerr("  FAIL - " + message)


func _finish() -> void:
	Engine.time_scale = 1.0
	paused = false
	await SaveSandbox.cleanup(self)
	print("")
	if _failures == 0:
		print("PASS: %d개 검사 모두 통과" % _checks)
	else:
		printerr("FAIL: %d개 검사 중 %d개 실패" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
