extends SceneTree
## 타이틀 → 평일 → 주말 → 엔딩 → 타이틀 한 바퀴(#55) 헤드리스 통합 테스트.
##
## 실행: godot --headless --path . --script tests/test_full_loop.gd
## 하나라도 실패하면 종료 코드 1로 끝난다.
##
## 1. 타이틀에서 "게임 시작" 버튼을 눌러 Scene 1 에 도착하고 새 게임 상태(은별 호감도 30)인지 확인한다.
## 2. Scene 11 부터 실제 씬 연결만 따라 평일 → 주말 → 엔딩 → 타이틀까지 자동으로 진행한다.
##    호감도·플래그를 테스트가 직접 넣지 않는다. 오직 아래 PATHS 의 선택(입력)만으로 엔딩이 갈린다.
##      happy : 평일 최선 → DM 약속 → 데이트 최선 + 범서·승호와 놀기(단서) → 열린 선택지
##      normal: 위와 같지만 단서를 얻지 않고, 결정적 순간에서 열린 선택지가 아닌 것을 고름 (1번은 잠김)
##      bad   : 평일에 호감도를 올리지 않음 → 약속 없음 → 호감도 부족
##
## 자동 입력: 대사 넘기기와 포커스가 있는 버튼은 Enter(ui_accept), 나머지 버튼은 마우스 클릭.
## 호감도 기대값은 대본(.dialogue)의 임시 수치를 따른다. 대본 수치를 바꾸면 여기도 바꾼다.
## 씬 스크립트는 GameState autoload 를 쓰므로 preload 하지 않고 씬 경로만 적는다.

const SaveSandbox = preload("res://tests/save_sandbox.gd")
const TITLE_SCENE_PATH: String = "res://scenes/title.tscn"
const SCENE1_PATH: String = "res://scenes/scene1.tscn"
const SCENE11_PATH: String = "res://scenes/scene11.tscn"
const LOOP_SCENE_PATH: String = "res://scenes/weekday_loop.tscn"
const WEEKEND_SCENE_PATH: String = "res://scenes/weekend.tscn"
const ENDING_SCENE_PATH: String = "res://scenes/ending.tscn"
const TIME_SCALE: float = 10.0
## 한 경로마다 실제 시간 기준 제한
const TIMEOUT_MSEC: int = 240000
const START_AFFECTION: int = 30
const DATE_LABEL: String = "은별과 데이트"
const STUDY_LABEL: String = "집에서 공부"
const FRIENDS_LABEL: String = "범서·승호와 놀기"

## 경로마다: 평일 점심(2번 시간대) 행동 번호, 방과후(3번 시간대) 행동 번호, DM 답장 번호,
## 주말 칸마다 고를 메뉴 문구(데이트가 없으면 4칸 모두 아래 순서대로), 결정적 순간에서 고를 번호,
## 기대 엔딩, 기대 최종 호감도
const PATHS: Array = [
	{
		"name": "happy", "lunch": 0, "after": 0, "dm_reply": 0,
		"slots": [DATE_LABEL, FRIENDS_LABEL, STUDY_LABEL, STUDY_LABEL], "moment_pick": 0,
		# 30 + 평일 42 + DM +2 + 데이트 +26 (장소 5 + 대화 3 + 3 + 성공 15) = 100 (상한)
		"expected": "happy", "affection": 100,
	},
	{
		"name": "normal", "lunch": 0, "after": 0, "dm_reply": 0,
		"slots": [DATE_LABEL, STUDY_LABEL, STUDY_LABEL, STUDY_LABEL], "moment_pick": 1,
		"expected": "normal", "affection": 100,
	},
	{
		"name": "bad", "lunch": 1, "after": 2, "dm_reply": 1,
		# 30 + 고정 이벤트 +5 = 35. 친구 단계(30~59)라 약속 거절. 답장 2번은 호감도 변화 없음
		"slots": [STUDY_LABEL, STUDY_LABEL, STUDY_LABEL, STUDY_LABEL], "moment_pick": 1,
		"expected": "bad", "affection": 35,
	},
]
## 데이트 선택지 번호: 장소 1번(봉사), 대화 1번, 마무리 1번
const DATE_CHOICES: Array = [0, 0, 0]

var _failures: int = 0
var _checks: int = 0
var _game_state: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 씬을 열면 자동 저장이 되므로, 플레이어의 실제 저장(user://saves) 대신 테스트 전용 폴더를 쓴다 (#79)
	SaveSandbox.use(self, "full_loop")
	_game_state = root.get_node("GameState")
	Engine.time_scale = TIME_SCALE
	await _test_title_start()
	for path in PATHS:
		await _test_path(path)
	_finish()


# --- 1. 타이틀 → Scene 1 ---

func _test_title_start() -> void:
	print("[타이틀 → 게임 시작 → Scene 1]")
	# 이전 판의 흔적이 남아 있어도 게임 시작 버튼이 새 게임 상태로 만든다
	_game_state.affection["eunbyeol"] = 77
	_game_state.set_flag("leftover", true)
	change_scene_to_file(TITLE_SCENE_PATH)
	await process_frame
	await process_frame
	var title: Node = current_scene
	_check(title != null and title.scene_file_path == TITLE_SCENE_PATH, "타이틀 씬이 열림")
	if title == null:
		return
	var start_button: Button = title.get_node("ParallaxLayer/Button")
	await create_timer(1.5, true, false, true).timeout # 타이틀 글씨가 나타나는 시간
	_click(start_button.get_global_rect().get_center())
	var start := Time.get_ticks_msec()
	while not (current_scene != null and current_scene.scene_file_path == SCENE1_PATH) and Time.get_ticks_msec() - start < 60000:
		await create_timer(0.05, true, false, true).timeout
	_check(current_scene != null and current_scene.scene_file_path == SCENE1_PATH, "게임 시작 버튼으로 Scene 1 에 도착")
	_check(_game_state.get_affection("eunbyeol") == START_AFFECTION, "새 게임 은별 호감도 %d (실제 %d)" % [START_AFFECTION, _game_state.get_affection("eunbyeol")])
	_check(not _game_state.has_flag("leftover"), "이전 플래그가 비워짐")
	# 11개 장면은 이 테스트의 대상이 아니다. Scene 11 로 건너뛴다


# --- 2. Scene 11 → … → 타이틀 ---

func _test_path(path: Dictionary) -> void:
	print("[한 바퀴: %s 경로]" % path["name"])
	_game_state.start_new_game() # Scene 1 부터 온 것과 같은 상태
	var log := {
		"scenes": [], "decided": "", "card_kind": "", "card_text": "", "card_title": "", "timed_out": false,
		"menu": false, "reply": false, "reply_pos": Vector2.ZERO, "reply_stable": 0, "weekday_choices": [], "weekend_menus": [], "moment_locked": null,
		"date_choices_made": 0, "affection_at_weekend": -1, "affection_at_ending": -1, "clue_at_ending": false,
	}
	# 씬마다 시그널을 트리에 들어올 때 연결한다 (첫 단계 시그널을 놓치지 않도록)
	var on_added := func(node: Node):
		var scene_path := String(node.scene_file_path)
		if node.get_parent() != root or scene_path == "":
			return
		log["scenes"].append(scene_path)
		if node.has_signal("menu_shown"):
			node.menu_shown.connect(func(labels):
				log["menu"] = true
				if scene_path == WEEKEND_SCENE_PATH:
					log["weekend_menus"].append(labels)
				else:
					log["weekday_choices"].append([_game_state.day, _game_state.time_slot, labels]))
		if scene_path == WEEKEND_SCENE_PATH:
			node.get_node("PhoneDM").replies_shown.connect(func(_labels): log["reply"] = true)
		if scene_path == ENDING_SCENE_PATH:
			node.ending_decided.connect(func(kind):
				log["decided"] = kind
				log["affection_at_ending"] = _game_state.get_affection("eunbyeol")
				log["clue_at_ending"] = _game_state.has_flag("clue_eunbyeol_volunteer"))
			node.card_shown.connect(func(kind, text):
				log["card_kind"] = kind
				log["card_text"] = text
				log["card_title"] = node.card_title.text)
	node_added.connect(on_added)
	change_scene_to_file(SCENE11_PATH)
	await process_frame
	await process_frame

	var date_pick_index := 0
	var start := Time.get_ticks_msec()
	var left_ending := false
	while true:
		if Time.get_ticks_msec() - start > TIMEOUT_MSEC:
			log["timed_out"] = true
			break
		var scene: Node = current_scene
		if scene == null or not is_instance_valid(scene):
			await create_timer(0.05, true, false, true).timeout
			continue
		var scene_path: String = scene.scene_file_path
		if scene_path == ENDING_SCENE_PATH:
			left_ending = true
		if left_ending and scene_path == TITLE_SCENE_PATH:
			break
		match scene_path:
			SCENE11_PATH:
				var player: Control = scene.get_node("ParallaxLayer/CanvasLayer/Control")
				if player.is_active and not player.is_transitioning:
					_press_enter()
			LOOP_SCENE_PATH:
				_drive_weekday(scene, path, log)
			WEEKEND_SCENE_PATH:
				date_pick_index = _drive_weekend(scene, path, log, date_pick_index)
			ENDING_SCENE_PATH:
				_drive_ending(scene, path, log)
		await create_timer(0.05, true, false, true).timeout
	node_added.disconnect(on_added)

	var expected_scenes: Array = [SCENE11_PATH, LOOP_SCENE_PATH, WEEKEND_SCENE_PATH, ENDING_SCENE_PATH, TITLE_SCENE_PATH]
	_check(not log["timed_out"], "제한 시간 안에 한 바퀴 끝남")
	_check(log["scenes"] == expected_scenes or _starts_with_in_order(log["scenes"], expected_scenes), "Scene 11 → 평일 루프 → 주말 → 엔딩 → 타이틀 순서로 이어짐 (%s)" % [log["scenes"]])
	_check(log["affection_at_ending"] == path["affection"], "엔딩 판정 때 은별 호감도 %d (실제 %d)" % [path["affection"], log["affection_at_ending"]])
	_check(log["decided"] == path["expected"] and log["card_kind"] == path["expected"], "엔딩 %s (판정 %s, 카드 %s)" % [path["expected"], log["decided"], log["card_kind"]])
	_check(log["clue_at_ending"] == (path["slots"].has(FRIENDS_LABEL)), "단서는 '%s' 를 한 경로에서만 얻음 (엔딩 때 단서 %s)" % [FRIENDS_LABEL, log["clue_at_ending"]])
	if path["name"] == "happy":
		_check(log["moment_locked"] == false, "단서가 있어 결정적 순간 1번이 열려 있음")
	else:
		_check(log["moment_locked"] == true, "단서가 없어 결정적 순간 1번이 잠겨 있음")
	_check(log["card_text"].contains("은별 호감도  %d" % path["affection"]), "엔딩 카드에 최종 호감도 %d" % path["affection"])
	if path["name"] == "bad":
		_check(log["card_text"].contains("약속을 잡지 못했다"), "배드 엔딩 카드에 힌트 한 줄 (약속 없음)")
		var weekend_menu_has_date: bool = log["weekend_menus"].any(func(m): return m.has(DATE_LABEL))
		_check(not weekend_menu_has_date, "약속이 없으니 주말 메뉴에 데이트가 없음")
	else:
		_check(not log["card_text"].contains("[자리표시]"), "해피·노멀 카드에는 힌트가 없음")
		_check(log["weekend_menus"].size() == 4 and log["weekend_menus"][0].has(DATE_LABEL), "약속이 성사되어 주말 첫 칸 메뉴에 데이트")
	_check(_game_state.get_affection("eunbyeol") == START_AFFECTION and _game_state.flags.is_empty(), "타이틀로 돌아오면 새 게임 상태 (은별 %d, 플래그 %s)" % [_game_state.get_affection("eunbyeol"), _game_state.flags])
	_check(_game_state.day == 0 and _game_state.time_slot == 0 and not _game_state.has_appointment(), "날짜·시간대·약속도 처음으로")
	print("    결과: %s / 카드 '%s' / %s" % [path["name"], log["card_title"], String(log["card_text"]).replace("\n", " ")])


func _starts_with_in_order(actual: Array, expected: Array) -> bool:
	# 타이틀이 한 번 더 들어올 수 있으니 expected 가 순서대로 들어 있는지만 본다
	var index := 0
	for item in actual:
		if index < expected.size() and item == expected[index]:
			index += 1
	return index == expected.size()


## 평일 루프: 점심(2번 시간대)·방과후(3번 시간대) 행동을 경로대로 고른다.
func _drive_weekday(loop: Node, path: Dictionary, log: Dictionary) -> void:
	if log["menu"]:
		if loop.action_menu.modulate.a < 0.99:
			return
		log["menu"] = false
		var index: int = path["lunch"] if _game_state.time_slot == 2 else path["after"]
		if index == 0:
			_press_enter()
		else:
			_click(loop.action_buttons[index].get_global_rect().get_center())
		return
	if loop.action_menu.visible:
		return
	var player: Control = loop.dialogue_player
	if player.is_active and not player.is_transitioning:
		_press_enter()


## 주말: DM 답장, 칸마다 메뉴, 데이트 선택지, 일요일 밤 정리. 다음 데이트 선택지 번호 위치를 돌려준다.
func _drive_weekend(weekend: Node, path: Dictionary, log: Dictionary, date_pick_index: int) -> int:
	var dm: Control = weekend.phone_dm
	var player: Control = weekend.dialogue_player
	if dm.visible:
		if log["reply"] and dm.reply_buttons.size() > 0:
			# 답장 버튼이 올라오는 동안 자리가 움직이므로, 위치가 몇 번 연속 같을 때 누른다
			var pos: Vector2 = dm.reply_buttons[path["dm_reply"]].get_global_rect().get_center()
			if pos == log["reply_pos"]:
				log["reply_stable"] += 1
			else:
				log["reply_pos"] = pos
				log["reply_stable"] = 0
			if log["reply_stable"] >= 4:
				log["reply"] = false
				log["reply_stable"] = 0
				_click(pos)
		elif dm.close_button.visible:
			_press_enter()
	elif weekend.summary_panel.visible:
		if weekend.summary_panel.modulate.a >= 0.99:
			_press_enter()
	elif log["menu"]:
		if weekend.action_menu.modulate.a >= 0.99:
			log["menu"] = false
			var labels: Array = log["weekend_menus"].back()
			var want: String = path["slots"][log["weekend_menus"].size() - 1]
			var index := labels.find(want)
			if index < 0:
				_check(false, "주말 메뉴에 '%s' 가 있음 (%s)" % [want, labels])
				index = 0
			if index == 0:
				_press_enter()
			else:
				_click(weekend.action_buttons[index].get_global_rect().get_center())
	elif player.is_choosing:
		if player.choice_container.modulate.a >= 0.99 and player.offered_responses.size() > 0:
			var pick: int = DATE_CHOICES[date_pick_index] if date_pick_index < DATE_CHOICES.size() else 0
			log["date_choices_made"] += 1
			_click(player.choice_buttons[pick].get_global_rect().get_center())
			return date_pick_index + 1
	elif player.is_active and not player.is_transitioning:
		_press_enter()
	return date_pick_index


## 엔딩: 결정적 순간 선택지를 경로대로 고르고, 카드의 버튼을 누른다.
func _drive_ending(ending: Node, path: Dictionary, log: Dictionary) -> void:
	var player: Control = ending.dialogue_player
	if ending.card_panel.visible:
		if ending.card_panel.modulate.a >= 0.99 and not ending.title_button.disabled:
			_press_enter()
	elif player.is_choosing:
		if player.choice_container.modulate.a >= 0.99 and player.offered_responses.size() > 0:
			log["moment_locked"] = player.choice_buttons[0].locked
			_click(player.choice_buttons[path["moment_pick"]].get_global_rect().get_center())
	elif player.is_active and not player.is_transitioning:
		_press_enter()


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
