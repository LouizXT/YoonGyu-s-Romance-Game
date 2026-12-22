extends SceneTree
## 재사용 대사창 씬(#84) 헤드리스 테스트.
##
## 실행: godot --headless --path . --script tests/test_dialogue_player.gd
## 하나라도 실패하면 종료 코드 1로 끝난다.
##
## 1. 씬 22개가 모두 scenes/dialogue_player.tscn 인스턴스를 쓰고, 그 인스턴스의 owner 가 바깥 씬의 루트다
## 2. 평일·주말·엔딩·본편(씬 4)의 재생기에서 선택지 4개: 모두 보이고, 서로 겹치지 않고, 화면 안이며,
##    이름표를 덮지 않고, 네 번째를 클릭하면 그 갈래로 진행된다
## 3. 선택지 4개 다음에 2개: 버튼 2개만 보이고 위치가 처음부터 2개일 때와 같다
## 4. embedded 에서 [#blackout] 대사가 있어도 화면을 덮는 검은 노드가 없다
##
## 자동 입력: 대사 넘기기는 Enter(ui_accept), 선택지는 마우스 클릭.
## 재생기만 씬에서 떼어 쓰므로 씬의 다른 진행(평일 루프·주말·엔딩)은 시작하지 않는다.

const SaveSandbox = preload("res://tests/save_sandbox.gd")
const PLAYER_SCENE_PATH: String = "res://scenes/dialogue_player.tscn"
const PLAYER_SCRIPT_PATH: String = "res://scripts/dialogue_player.gd"
const TIME_SCALE: float = 10.0

## 재생기를 쓰는 씬과 그 안의 재생기 위치 (본편 19개는 ParallaxLayer/CanvasLayer/Control)
const MAIN_SCENES: Array = [
	"scene1", "scene2", "scene3", "scene4", "scene4-1", "scene4-2", "scene5", "scene6", "scene7",
	"scene8", "scene8-1", "scene8-2", "scene9", "scene9-1", "scene9-2", "scene10", "scene10-1", "scene10-2", "scene11",
]
const MAIN_PLAYER_PATH: String = "ParallaxLayer/CanvasLayer/Control"
## 선택지 4개 시험에 쓰는 씬: [씬 경로, 재생기 경로]
const CHOICE_SCENES: Array = [
	["res://scenes/weekday_loop.tscn", "DialoguePlayer"],
	["res://scenes/weekend.tscn", "DialoguePlayer"],
	["res://scenes/ending.tscn", "DialoguePlayer"],
	["res://scenes/scene4.tscn", MAIN_PLAYER_PATH],
]

const TEST_SCRIPT: String = """
~ four
주인공: 질문
- 첫째
	주인공: 첫째 갈래
- 둘째
	주인공: 둘째 갈래
- 셋째
	주인공: 셋째 갈래
- 넷째
	주인공: 넷째 갈래
=> END

~ two
주인공: 질문
- 가
	주인공: 가 갈래
- 나
	주인공: 나 갈래
=> END

~ flash
주인공: 시작
주인공: 회상 [#blackout]
주인공: 끝
=> END
"""

var _failures: int = 0
var _checks: int = 0
var _resource: Resource


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 재생기를 트리에 올리면 본편 체크포인트가 저장될 수 있으므로 테스트 전용 저장 폴더를 쓴다 (#79)
	SaveSandbox.use(self, "dialogue_player")
	Engine.time_scale = TIME_SCALE
	_resource = root.get_node("DialogueManager").create_resource_from_text(TEST_SCRIPT)
	_test_scene_instances()
	for entry in CHOICE_SCENES:
		await _test_four_choices(entry[0], entry[1])
	await _test_four_then_two()
	await _test_embedded_blackout()
	_finish()


# --- 1. 씬 22개가 공용 씬을 쓴다 ---

func _scene_paths() -> Array:
	var paths: Array = ["res://scenes/weekday_loop.tscn", "res://scenes/weekend.tscn", "res://scenes/ending.tscn"]
	for name in MAIN_SCENES:
		paths.append("res://scenes/%s.tscn" % name)
	return paths


func _test_scene_instances() -> void:
	print("[씬 22개: 공용 대사창 씬 인스턴스]")
	var paths := _scene_paths()
	_check(paths.size() == 22, "검사할 씬이 22개 (%d개)" % paths.size())
	for path in paths:
		var inst: Node = (load(path) as PackedScene).instantiate()
		var player := _find_player(inst)
		if player == null:
			_check(false, "%s: 대사 재생기를 찾지 못함" % path.get_file())
			inst.free()
			continue
		var is_instance: bool = player.scene_file_path == PLAYER_SCENE_PATH
		var owner_ok: bool = player.owner == inst
		var children_ok: bool = player.get_node("DialogueBox").owner == player and player.get_node("ChoiceContainer").owner == player
		_check(is_instance and owner_ok and children_ok, "%s: 재생기는 공용 씬 인스턴스이고 owner 는 씬 루트 (인스턴스 %s, owner %s, 자식 owner %s)" % [path.get_file(), is_instance, owner_ok, children_ok])
		inst.free()


# --- 2. 선택지 4개 ---

func _test_four_choices(scene_path: String, player_path: String) -> void:
	print("[선택지 4개: %s]" % scene_path.get_file())
	var player := _extract_player(scene_path, player_path)
	await process_frame
	player.play(_resource, "four")
	await _wait_for_choices(player)
	await process_frame
	var shown: Array = player.choice_buttons.filter(func(b): return b.visible)
	_check(shown.size() == 4, "버튼 4개가 모두 보임 (%d개)" % shown.size())
	_check(shown.map(func(b): return b.text) == ["첫째", "둘째", "셋째", "넷째"], "버튼 문구가 대본 순서대로")
	# 헤드리스의 창 크기는 설계 해상도와 다르므로 프로젝트 설정의 화면 크기를 쓴다
	var screen := Rect2(Vector2.ZERO, Vector2(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height")))
	var name_rect: Rect2 = player.character_name_label.get_global_rect()
	var overlap := false
	var inside := true
	var covers_name := false
	for i in shown.size():
		var rect: Rect2 = shown[i].get_global_rect()
		if not screen.encloses(rect):
			inside = false
		if rect.intersects(name_rect):
			covers_name = true
		for j in range(i + 1, shown.size()):
			if rect.intersects(shown[j].get_global_rect()):
				overlap = true
	_check(not overlap, "버튼끼리 겹치지 않음")
	_check(inside, "버튼이 모두 화면 안 (%s)" % [shown.map(func(b): return b.get_global_rect())])
	_check(not covers_name, "이름표(CharacterNameLabel)를 덮지 않음")
	_click(shown[3].get_global_rect().get_center())
	await _wait_for(func(): return player.current_line != null and player.current_line.text == "넷째 갈래")
	_check(player.current_line.text == "넷째 갈래", "네 번째를 클릭하면 넷째 갈래로 진행됨 (%s)" % player.current_line.text)
	player.queue_free()
	await process_frame


# --- 3. 4개 다음에 2개 ---

func _test_four_then_two() -> void:
	print("[선택지 4개 다음에 2개]")
	# 처음부터 2개일 때의 위치
	var fresh := _extract_player("res://scenes/weekday_loop.tscn", "DialoguePlayer")
	await process_frame
	fresh.play(_resource, "two")
	await _wait_for_choices(fresh)
	await process_frame
	var expected: Array = fresh.choice_buttons.filter(func(b): return b.visible).map(func(b): return b.get_global_rect())
	fresh.queue_free()
	await process_frame

	var player := _extract_player("res://scenes/weekday_loop.tscn", "DialoguePlayer")
	await process_frame
	player.play(_resource, "four")
	await _wait_for_choices(player)
	_click(player.choice_buttons[0].get_global_rect().get_center())
	await _wait_for_end(player)
	_check(not player.is_playing, "4개짜리 장면이 끝남")
	player.play(_resource, "two")
	await _wait_for_choices(player)
	await process_frame
	var shown: Array = player.choice_buttons.filter(func(b): return b.visible)
	_check(player.choice_buttons.size() == 4 and shown.size() == 2, "만든 버튼은 4개 그대로, 보이는 것은 2개 (%d개 중 %d개)" % [player.choice_buttons.size(), shown.size()])
	_check(shown.map(func(b): return b.get_global_rect()) == expected, "위치가 처음부터 2개일 때와 같음 (%s / %s)" % [shown.map(func(b): return b.get_global_rect()), expected])
	_check(shown.map(func(b): return b.text) == ["가", "나"], "버튼 문구가 새 선택지로 바뀜")
	_click(shown[1].get_global_rect().get_center())
	await _wait_for(func(): return player.current_line != null and player.current_line.text == "나 갈래")
	_check(player.current_line.text == "나 갈래", "두 번째를 클릭하면 나 갈래로 진행됨")
	player.queue_free()
	await process_frame


# --- 4. embedded 의 [#blackout] ---

func _test_embedded_blackout() -> void:
	print("[embedded: [#blackout] 이 화면을 덮지 않음]")
	var player := _extract_player("res://scenes/weekday_loop.tscn", "DialoguePlayer")
	await process_frame
	player.play(_resource, "flash")
	var covered := false
	var start := Time.get_ticks_msec()
	var saw_blackout_line := false
	while player.is_playing and Time.get_ticks_msec() - start < 30000:
		if player.is_active and not player.is_transitioning and not player.is_choosing:
			if player.current_line != null and player.current_line.has_tag("blackout"):
				saw_blackout_line = true
			_press_enter()
		for child in player.get_children():
			if child is ColorRect and child.is_visible_in_tree():
				covered = true
		await create_timer(0.05, true, false, true).timeout
	_check(saw_blackout_line, "[#blackout] 대사까지 재생됨")
	_check(not covered, "재생 내내 화면을 덮는 검은 노드가 보이지 않음")
	_check(player.black_screen == null, "embedded 재생기는 검은 화면을 쓰지 않음")
	_check(not player.is_playing, "장면이 끝까지 재생됨")
	player.queue_free()
	await process_frame


# --- 도우미 ---

func _find_player(node: Node) -> Node:
	var script: Script = node.get_script()
	if script != null and script.resource_path == PLAYER_SCRIPT_PATH:
		return node
	for child in node.get_children():
		var found := _find_player(child)
		if found != null:
			return found
	return null


## 씬에서 재생기만 떼어 루트에 붙인다. 본편 씬의 재생기는 자동 시작하지 않도록 embedded 로 바꾼다.
func _extract_player(scene_path: String, player_path: String) -> Control:
	var holder: Node = (load(scene_path) as PackedScene).instantiate()
	var player: Control = holder.get_node(player_path)
	player.embedded = true
	player.get_parent().remove_child(player)
	holder.free()
	root.add_child(player)
	return player


## 질문 대사를 Enter 로 넘겨 선택지가 다 올라올 때까지 기다린다.
func _wait_for_choices(player: Control) -> void:
	var start := Time.get_ticks_msec()
	while not (player.is_choosing and player.choice_container.modulate.a >= 0.99) and Time.get_ticks_msec() - start < 20000:
		if player.is_active and not player.is_transitioning and not player.is_choosing:
			_press_enter()
		await create_timer(0.05, true, false, true).timeout


## 선택 뒤 이어지는 대사를 Enter 로 넘기며 장면이 끝나길 기다린다.
func _wait_for_end(player: Control) -> void:
	var start := Time.get_ticks_msec()
	while player.is_playing and Time.get_ticks_msec() - start < 20000:
		if player.is_active and not player.is_transitioning and not player.is_choosing:
			_press_enter()
		await create_timer(0.05, true, false, true).timeout


func _wait_for(condition: Callable) -> void:
	var start := Time.get_ticks_msec()
	while not condition.call() and Time.get_ticks_msec() - start < 20000:
		await create_timer(0.05, true, false, true).timeout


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
