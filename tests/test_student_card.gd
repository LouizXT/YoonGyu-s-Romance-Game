extends SceneTree
## 학생증 화면·관계 노트(#116) 헤드리스 테스트.
##
## 실행: godot --headless --path . --script tests/test_student_card.gd
## 하나라도 실패하면 종료 코드 1로 끝난다.
##
## 1. 관계 노트 값(relation_note.gd): 시작 상태, 호감도 경계와 관계 단계, 단서·결정적 순간·데이트 결과
## 2. 엔딩 판정과의 일치: 노트를 모두 이룬 상태 ⇔ judge() 가 happy, 규칙 값을 바꾸면 둘이 함께 바뀜
## 3. 화면: 얻지 않은 단서의 내용이 어느 글씨에도 없음, 이룸·아직·놓침 표시, 학생 정보
## 4. 일시정지 메뉴: 버튼 순서, 열고 닫기(ESC·돌아가기), GameState·체크포인트가 그대로
##
## GameState·PauseMenu 등 autoload 를 쓰는 스크립트는 preload 하지 않고 실행 중에 load 하거나 root.get_node 로 찾는다.
## 저장은 테스트 전용 폴더(user://test_saves_student_card)만 쓰고 끝나면 지운다.

const SaveSandbox = preload("res://tests/save_sandbox.gd")
const NOTE_PATH: String = "res://scripts/relation_note.gd"
const ENDING_PATH: String = "res://scripts/ending.gd"
const CARD_SCENE_PATH: String = "res://scenes/student_card.tscn"
const SCENE5_PATH: String = "res://scenes/scene5.tscn"
const CLUE: String = "clue_eunbyeol_volunteer"
const OPENED: String = "moment_eunbyeol_opened"
const CLUE_TEXT: String = "은별은 주말마다 봉사를 다닌다"
const CLUE_WORD: String = "봉사"
const TIMEOUT_MSEC: int = 60000

var _failures: int = 0
var _checks: int = 0
var _gs: Node
var _pm: Node
var _sm: Node
var _note: GDScript
var _ending_script: GDScript
var _rule: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_gs = root.get_node("GameState")
	_pm = root.get_node("PauseMenu")
	_sm = root.get_node("SaveManager")
	SaveSandbox.use(self, "student_card")
	_note = load(NOTE_PATH)
	_ending_script = load(ENDING_PATH)
	_rule = _ending_script.load_rules(_ending_script.RULES_PATH).get("eunbyeol", {})

	_test_note_values()
	_test_matches_ending()
	await _test_screen()
	await _test_pause_menu()
	_finish()


# --- 1. 관계 노트 값 ---

func _reset() -> void:
	_gs.start_new_game()


func _states(note: Dictionary) -> Array:
	return note["conditions"].map(func(c): return c["state"])


func _texts(note: Dictionary) -> Array:
	return note["conditions"].map(func(c): return c["text"])


func _test_note_values() -> void:
	print("[관계 노트 값]")
	_reset()
	var note: Dictionary = _note.build("eunbyeol", _rule)
	_check(note["name"] == "은별" and note["affection"] == 30 and note["stage"] == "친구", "시작: 은별, 호감도 30, 친구")
	_check(note["conditions"].map(func(c): return c["kind"]) == ["date", "affection", "clue", "moment"], "조건 4개: 데이트, 호감도, 단서, 결정적 순간")
	_check(_states(note) == ["open", "open", "open", "open"], "시작: 모두 아직")
	var texts: Array = _texts(note)
	_check(texts[0] == "주말 데이트 성공하기 (약속은 호감도 %d부터)" % _gs.APPOINTMENT_MIN_AFFECTION, "데이트 문구의 약속 기준은 GameState 상수(%d)" % _gs.APPOINTMENT_MIN_AFFECTION)
	_check(texts[1] == "호감도 %d 이상" % int(_rule["min_affection"]), "호감도 문구의 기준은 규칙의 min_affection")
	_check(texts[2].begins_with("???") and texts[3].begins_with("???"), "모르는 단서와 결정적 순간은 ???")
	_check(not "".join(texts).contains(CLUE_WORD) and not "".join(texts).contains(CLUE_TEXT), "시작: 단서 내용이 결과 어디에도 없음")
	_check(not "".join(texts).contains("{"), "문구에 채우지 않은 자리({...})가 남지 않음")

	# 호감도 경계와 단계
	var min_affection: int = int(_rule["min_affection"])
	_gs.affection["eunbyeol"] = min_affection - 1
	_check(_states(_note.build("eunbyeol", _rule))[1] == "open", "호감도 %d: 아직" % (min_affection - 1))
	_gs.affection["eunbyeol"] = min_affection
	_check(_states(_note.build("eunbyeol", _rule))[1] == "done", "호감도 %d: 이룸" % min_affection)
	var stages: Array = [[0, "아는 사이"], [29, "아는 사이"], [30, "친구"], [59, "친구"], [60, "썸"], [79, "썸"], [80, "특별한 사이"], [100, "특별한 사이"]]
	for s in stages:
		_check(_note.stage_name(s[0]) == s[1], "호감도 %d → %s" % [s[0], s[1]])

	# 단서와 결정적 순간
	_reset()
	_gs.set_flag(CLUE, true)
	note = _note.build("eunbyeol", _rule)
	_check(_states(note)[2] == "done" and _texts(note)[2] == CLUE_TEXT, "단서를 얻으면 내용으로 바뀌고 이룸")
	_check(_states(note)[3] == "open" and _texts(note)[3].begins_with("???"), "단서만 얻어서는 결정적 순간은 아직 ???")
	_gs.set_flag(OPENED, true)
	note = _note.build("eunbyeol", _rule)
	_check(_states(note)[3] == "done" and _texts(note)[3] == "마음을 여는 말을 했다", "결정적 순간의 선택을 하면 내용으로 바뀌고 이룸")
	_gs.set_flag(OPENED, false)
	_check(_states(_note.build("eunbyeol", _rule))[3] == "open", "플래그가 false 면 아직")

	# 데이트 결과
	_reset()
	_gs.set_flag("date_result_eunbyeol", "success")
	_check(_states(_note.build("eunbyeol", _rule))[0] == "done", "데이트 성공: 이룸")
	_gs.set_flag("date_result_eunbyeol", "fail")
	_check(_states(_note.build("eunbyeol", _rule))[0] == "missed", "데이트 실패: 놓침")
	_check(_states(_note.build("eunbyeol", _rule)).count("missed") == 1, "놓친 것은 데이트뿐")

	# 규칙 모양
	_check(_note.build("eunbyeol", {}) ["conditions"].is_empty(), "note 가 없는 규칙은 조건이 없음")
	_check(_note.build("x", {"note": [{"kind": "모르는 종류", "text": "a"}]})["conditions"].is_empty(), "모르는 종류의 조건은 건너뜀")
	_reset()


# --- 2. 엔딩 판정과의 일치 ---

func _judge(rule: Dictionary) -> String:
	var ending: Control = _ending_script.new()
	ending.rules = {"eunbyeol": rule}
	var kind: String = ending.judge()
	ending.free()
	return kind


func _test_matches_ending() -> void:
	print("[엔딩 판정과의 일치]")
	var min_affection: int = int(_rule["min_affection"])
	for affection in [min_affection - 1, min_affection]:
		for clue in [false, true]:
			for opened in [false, true]:
				_reset()
				_gs.affection["eunbyeol"] = affection
				_gs.set_flag("date_result_eunbyeol", "success")
				if clue:
					_gs.set_flag(CLUE, true)
				if opened:
					_gs.set_flag(OPENED, true)
				var all_done: bool = _states(_note.build("eunbyeol", _rule)).all(func(s): return s == "done")
				var judged: String = _judge(_rule)
				_check(all_done == (judged == "happy"), "호감도 %d, 단서 %s, 선택 %s: 노트 모두 이룸 %s ⇔ 판정 %s" % [affection, clue, opened, all_done, judged])

	# 규칙 값을 바꾸면 노트와 판정이 함께 바뀐다
	_reset()
	_gs.affection["eunbyeol"] = 70
	_gs.set_flag("date_result_eunbyeol", "success")
	_gs.set_flag(CLUE, true)
	_gs.set_flag(OPENED, true)
	var low: Dictionary = _rule.duplicate(true)
	low["min_affection"] = 70
	var note: Dictionary = _note.build("eunbyeol", low)
	_check(_texts(note)[1] == "호감도 70 이상" and _states(note).all(func(s): return s == "done") and _judge(low) == "happy", "min_affection 70: 문구가 바뀌고 70 에서 모두 이룸, 판정 happy")
	_check(_states(_note.build("eunbyeol", _rule))[1] == "open" and _judge(_rule) == "bad", "원래 규칙에서는 70 이 아직이고 판정은 bad")
	var other_clue: Dictionary = _rule.duplicate(true)
	other_clue["clues"] = ["clue_other"]
	_check(_states(_note.build("eunbyeol", other_clue))[2] == "open" and _judge(other_clue) != "happy", "단서 플래그를 규칙에서 바꾸면 노트도 판정도 그 플래그를 봄")
	_gs.set_flag("clue_other", true)
	_gs.affection["eunbyeol"] = 90
	_check(_states(_note.build("eunbyeol", other_clue))[2] == "done" and _judge(other_clue) == "happy", "바꾼 플래그를 얻으면 이룸, 판정 happy")
	var other_flag: Dictionary = _rule.duplicate(true)
	other_flag["choice_flag"] = "moment_other"
	_check(_states(_note.build("eunbyeol", other_flag))[3] == "open" and _judge(other_flag) != "happy", "결정적 순간 플래그를 규칙에서 바꾸면 둘 다 따라감")
	_reset()

	# 규칙 파일에 더한 키가 기존 판정을 바꾸지 않음
	var ending: Control = _ending_script.new()
	ending.rules = _ending_script.load_rules(_ending_script.RULES_PATH)
	_check(ending.get_rule().get("note", []).size() == 4 and String(ending.get_rule().get("name", "")) == "은별", "규칙 파일에 name·note 가 있음")
	_check(_ending_script.decide(85, 85, true, true) == "happy" and _ending_script.decide(84, 85, true, true) == "bad", "decide() 는 그대로")
	ending.free()


# --- 3. 화면 ---

func _open_card() -> Control:
	var card: Control = (load(CARD_SCENE_PATH) as PackedScene).instantiate()
	root.add_child(card)
	card.open()
	return card


func _all_text(node: Node) -> String:
	var out: PackedStringArray = []
	_collect_text(node, out)
	return "\n".join(out)


func _collect_text(node: Node, out: PackedStringArray) -> void:
	if node is Label or node is Button:
		out.append(node.text)
	for child in node.get_children():
		_collect_text(child, out)


func _row_states(card: Control) -> Array:
	return card.condition_rows.map(func(r): return r["state"])


func _test_screen() -> void:
	print("[학생증 화면]")
	_reset()
	var card := _open_card()
	await process_frame
	var text := _all_text(card)
	_check(card.visible and card.back_button.has_focus(), "열면 보이고 돌아가기에 포커스")
	for expected in ["학생증", "이름", "주인공", "반·번호", "동아리", "은별 관계 노트", "친구", "30", "해피 엔딩 조건", "돌아가기"]:
		_check(text.contains(expected), "시작: 화면에 \"%s\"" % expected)
	_check(_row_states(card) == ["open", "open", "open", "open"], "시작: 조건 줄 4개 모두 아직")
	_check(not text.contains(CLUE_WORD) and not text.contains(CLUE_TEXT), "시작: 얻지 않은 단서 내용이 화면의 어느 글씨에도 없음")
	_check(text.contains("???") and not text.contains("(놓침)"), "시작: ??? 가 있고 놓침 표시는 없음")
	var field_values: Array = card.fields_box.get_children().map(func(r): return r.get_child(1).text)
	_check(field_values == ["주인공", "[자리표시]", "[자리표시]"], "학생 정보는 student_card.json 의 자리표시 그대로")

	# 진행 중: 단서 있음, 호감도 70대
	_gs.affection["eunbyeol"] = 72
	_gs.set_flag(CLUE, true)
	card.open()
	await process_frame
	text = _all_text(card)
	_check(text.contains(CLUE_TEXT) and text.contains("썸") and text.contains("72"), "진행 중: 단서 내용, 썸, 72")
	_check(_row_states(card) == ["open", "open", "done", "open"], "진행 중: 단서만 이룸")
	_check(card.notes_box.get_child_count() == 1, "관계 노트는 note 가 있는 캐릭터 한 명")
	var bar: ProgressBar = _find_bar(card)
	_check(bar != null and int(bar.value) == 72 and int(bar.max_value) == 100, "호감도 막대 72 / 100")

	# 모두 이룸
	_gs.affection["eunbyeol"] = 90
	_gs.set_flag("date_result_eunbyeol", "success")
	_gs.set_flag(OPENED, true)
	card.open()
	await process_frame
	text = _all_text(card)
	_check(_row_states(card) == ["done", "done", "done", "done"] and text.contains("마음을 여는 말을 했다") and not text.contains("???"), "모두 이룸: 4줄 이룸, ??? 없음")
	var styles: Array = card.condition_rows.map(func(r): return r["marker"].get_theme_stylebox("panel").bg_color)
	_check(styles.all(func(c): return c == card.ACCENT), "이룸 표시는 분홍으로 채움")

	# 데이트 실패
	_reset()
	_gs.set_flag("date_result_eunbyeol", "fail")
	card.open()
	await process_frame
	text = _all_text(card)
	_check(_row_states(card)[0] == "missed" and text.contains("(놓침)"), "데이트 실패: 놓침과 \"(놓침)\" 글자")
	var markers: Array = card.condition_rows.map(func(r): return r["marker"].get_theme_stylebox("panel").bg_color.to_html())
	var done_marker: String = card.ACCENT.to_html()
	_check(markers[0] != markers[1] and markers[0] != done_marker and markers[1] != done_marker, "놓침·아직·이룸의 표시 색이 서로 다름")
	_check(card.condition_rows[0]["label"].get_theme_color("font_color") != card.condition_rows[1]["label"].get_theme_color("font_color"), "놓침의 글씨는 흐림")

	# 줄바꿈 때문에 패널이 화면 밖으로 늘어나지 않음 (놓침 문구가 가장 길다)
	var panel_rect: Rect2 = card.get_node("Panel").get_global_rect()
	_check(panel_rect.position.y >= 0.0 and panel_rect.end.y <= 1080.0 and panel_rect.size.y < 1000.0, "패널이 1080 높이 화면 안에 들어옴 (%s)" % str(panel_rect))
	_check(card.condition_rows.all(func(r): return r["label"].size.y < 60.0), "조건 문구가 모두 한 줄")

	# 여닫아도 다시 그릴 때 줄이 쌓이지 않음
	card.open()
	card.open()
	await process_frame
	_check(card.condition_rows.size() == 4 and card.notes_box.get_child_count() == 1 and card.fields_box.get_child_count() == 3, "다시 열어도 줄이 쌓이지 않음")
	card.close()
	_check(not card.visible, "닫으면 보이지 않음")
	card.queue_free()
	await process_frame
	_reset()


func _find_bar(node: Node) -> ProgressBar:
	if node is ProgressBar:
		return node
	for child in node.get_children():
		var found := _find_bar(child)
		if found:
			return found
	return null


# --- 4. 일시정지 메뉴 ---

func _test_pause_menu() -> void:
	print("[일시정지 메뉴의 학생증]")
	_reset()
	change_scene_to_file(SCENE5_PATH)
	await _until(func(): return current_scene != null and current_scene.scene_file_path == SCENE5_PATH)
	await _until(func(): return _sm.has_checkpoint() and not root.get_node("SoundManager").is_changing_scene())
	await _until(func(): return _player() != null and _player().is_active)
	_player().typing_speed = 20.0
	await _press_cancel()
	_check(_pm.get_state() == "main" and paused, "ESC 로 메뉴가 열림")
	_check(_pm.card_button.text == "학생증", "메뉴에 학생증 버튼")
	var order: Array = [_pm.resume_button, _pm.card_button, _pm.save_button, _pm.load_button, _pm.settings_button, _pm.title_button]
	var ordered := true
	for i in order.size() - 1:
		ordered = ordered and order[i].get_global_rect().position.y < order[i + 1].get_global_rect().position.y
	_check(ordered, "메뉴 순서: 계속하기, 학생증, 저장하기, 불러오기, 설정, 타이틀로")
	var viewport_height: float = _pm.root_control.get_viewport_rect().size.y
	_check(_pm.title_button.get_global_rect().end.y < viewport_height and _pm.resume_button.get_global_rect().position.y > 0.0, "버튼 6개가 모두 화면 안에 있음")

	var before_state: Dictionary = _gs.to_dict()
	var before_checkpoint: Dictionary = _sm.get_checkpoint()
	var card: Control = _pm.student_card
	_click(_pm.card_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_pm.get_state() == "card" and card.visible and not _pm.main_panel.visible and paused, "학생증 → 학생증 화면, 게임은 계속 멈춰 있음")
	_check(card.back_button.has_focus(), "포커스는 돌아가기")
	_check(card.get_global_rect().size.x > 0 and card.get_node("Panel").get_global_rect().end.y < viewport_height, "화면이 뷰포트 안에 들어옴")
	await _press_cancel()
	_check(_pm.get_state() == "main" and not card.visible and _pm.main_panel.visible and paused and _pm.resume_button.has_focus(), "ESC: 메뉴로, 포커스는 계속하기")
	_click(_pm.card_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_click(card.back_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_pm.get_state() == "main" and not card.visible and paused, "돌아가기: 메뉴로")
	_check(_gs.to_dict() == before_state, "여닫은 뒤 GameState 가 그대로")
	_check(_sm.get_checkpoint() == before_checkpoint, "여닫은 뒤 체크포인트가 그대로")
	_check(_player().current_line != null, "게임 쪽 대사 상태가 살아 있음")

	# 열 때마다 지금 상태로 다시 그린다
	_gs.set_flag(CLUE, true)
	_click(_pm.card_button.get_global_rect().get_center())
	await process_frame
	_check(_all_text(card).contains(CLUE_TEXT), "열 때마다 새로 그림: 그 사이 얻은 단서가 보임")
	_gs.flags.erase(CLUE)
	await _press_cancel()
	await _press_cancel()
	_check(_pm.get_state() == "" and not paused, "메뉴에서 ESC: 게임으로")
	await _press_cancel()
	_click(_pm.card_button.get_global_rect().get_center())
	await process_frame
	_check(not _all_text(card).contains(CLUE_WORD), "단서를 잃은 상태로 다시 열면 내용이 없음")
	await _press_cancel()
	await _press_cancel()
	_reset()


# --- 도구 ---

func _real(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _until(condition: Callable) -> bool:
	var start := Time.get_ticks_msec()
	while not condition.call():
		if Time.get_ticks_msec() - start > TIMEOUT_MSEC:
			_check(false, "제한 시간 안에 조건에 도달")
			return false
		await _real(0.05)
	return true


func _player() -> Control:
	if current_scene == null:
		return null
	if "dialogue_player" in current_scene:
		return current_scene.dialogue_player
	return _find_player(current_scene)


func _find_player(node: Node) -> Control:
	if "choice_buttons" in node and "is_choosing" in node:
		return node
	for child in node.get_children():
		var found := _find_player(child)
		if found:
			return found
	return null


func _press_cancel() -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = "ui_cancel"
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame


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
	paused = false
	await SaveSandbox.cleanup(self)
	print("")
	if _failures == 0:
		print("PASS: %d개 검사 모두 통과" % _checks)
	else:
		printerr("FAIL: %d개 검사 중 %d개 실패" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
