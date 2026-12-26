extends SceneTree
## 대사 편의 기능 — 스킵·자동 넘김·대화 기록(#115) 헤드리스 테스트.
##
## 실행: godot --headless --path . --script tests/test_dialogue_control.gd
## 하나라도 실패하면 종료 코드 1로 끝난다.
##
## 1. DialogueControl 상태: 스킵·자동은 둘 중 하나만, 기록은 200개까지
## 2. 스킵: 씬 1 부터 입력 없이 씬 4 선택지까지(실제 걸린 시간을 출력), 선택지에서 꺼짐, 기록이 씬을 넘어 남음
## 3. 버튼 줄: 이름표·대사·선택지 4개와 겹치지 않음, 대화창을 따라 나타남
## 4. 버튼 클릭·단축키(L·A·S, 한글 입력 상태 포함)가 대사를 넘기지 않음. 스킵 버튼으로 끌 때 두 번 바뀌지 않음
## 5. 스킵 중 클릭·Enter 는 스킵만 끄고 대사를 넘기지 않음
## 6. 자동: 선택지까지 가서 기다리고, 고른 뒤 이어짐, 일시정지 중에는 넘어가지 않음
## 7. 스킵한 결과(호감도·플래그)가 직접 넘긴 것과 같음 (평일 장면 5개, 데이트 장면)
## 8. 스킵이 꺼지는 곳: 선택지, 행동 메뉴, 휴대폰 DM, 주말 정리, 엔딩 카드
## 9. 기록 화면: 순서, 열면 멈춤, ESC·L·"닫기"로 바로 게임으로, 닫는 입력이 대사를 넘기지 않음, 스크롤
## 10. 타이틀로 가거나 저장을 불러오면 기록·스킵·자동이 비워짐
##
## 자동 입력은 InputEvent 를 root.push_input 으로 보내(바로 처리된다) 실제 입력 경로를 거친다.
## 저장은 테스트 전용 폴더(user://test_saves_dialogue_control)만 쓴다. 씬을 여는 부분 말고는 Engine.time_scale 을 10 으로 둔다.
## DialogueControl·PauseMenu 등 autoload 는 preload 하지 않고 root.get_node 로 찾는다.

const SaveSandbox = preload("res://tests/save_sandbox.gd")
const SCENE1_PATH: String = "res://scenes/scene1.tscn"
const SCENE2_PATH: String = "res://scenes/scene2.tscn"
const SCENE3_PATH: String = "res://scenes/scene3.tscn"
const SCENE4_PATH: String = "res://scenes/scene4.tscn"
const SCENE41_PATH: String = "res://scenes/scene4-1.tscn"
const SCENE5_PATH: String = "res://scenes/scene5.tscn"
const TITLE_PATH: String = "res://scenes/title.tscn"
const LOOP_PATH: String = "res://scenes/weekday_loop.tscn"
const WEEKEND_PATH: String = "res://scenes/weekend.tscn"
const ENDING_PATH: String = "res://scenes/ending.tscn"
const MAIN_PLAYER_PATH: String = "ParallaxLayer/CanvasLayer/Control"
const TIME_SCALE: float = 10.0
const TIMEOUT_MSEC: int = 60000
const PINK: Color = Color(1.0, 0.7, 0.8)

const TEST_SCRIPT: String = """
~ many
주인공: 줄 1
주인공: 줄 2
주인공: 줄 3
주인공: 줄 4
주인공: 줄 5
주인공: 줄 6
주인공: 줄 7
주인공: 줄 8
주인공: 줄 9
주인공: 줄 10
주인공: 줄 11
주인공: 줄 12
=> END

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

~ auto
주인공: 첫째 줄
은별: 둘째 줄
주인공: 질문
- 가
	은별: 가를 골랐다
- 나
	은별: 나를 골랐다
주인공: 마지막 줄
=> END

~ flash
주인공: 시작
주인공: 회상 [#blackout]
주인공: 끝
=> END

~ bbcode
주인공: [b]굵게[/b] 글자
=> END
"""

## 데이트 대본의 set date_score 가 읽고 쓰는 상태 (weekend.gd 의 역할)
class DateState:
	var date_score: int = 0

var _failures: int = 0
var _checks: int = 0
var _dc: Node
var _pm: Node
var _sm: Node
var _gs: Node
var _resource: Resource


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSandbox.use(self, "dialogue_control")
	_dc = root.get_node("DialogueControl")
	_pm = root.get_node("PauseMenu")
	_sm = root.get_node("SaveManager")
	_gs = root.get_node("GameState")
	_resource = root.get_node("DialogueManager").create_resource_from_text(TEST_SCRIPT)

	_test_state()
	await _test_skip_to_scene4()
	_leave_scene()
	Engine.time_scale = TIME_SCALE
	_sm.mark_checkpoint(LOOP_PATH, "테스트")
	await _test_bar_layout()
	await _test_buttons_and_keys()
	await _test_skip_input()
	await _test_auto()
	await _test_skip_equals_manual()
	await _test_stop_points()
	await _test_log_screen()
	await _test_reset()
	await _test_load_during_alarm()
	_finish()


# --- 1. 상태 ---

func _test_state() -> void:
	print("[DialogueControl 상태]")
	_dc.reset()
	var changes := [0]
	var on_changed := func(): changes[0] += 1
	_dc.mode_changed.connect(on_changed)
	_check(not _dc.skip_on and not _dc.auto_on and _dc.log.is_empty(), "처음에는 둘 다 꺼져 있고 기록은 비어 있음")
	_dc.toggle_skip()
	_check(_dc.skip_on and not _dc.auto_on and changes[0] == 1, "스킵을 켬 (mode_changed 1번)")
	_dc.toggle_auto()
	_check(_dc.auto_on and not _dc.skip_on and changes[0] == 2, "자동을 켜면 스킵이 꺼짐")
	_dc.toggle_skip()
	_check(_dc.skip_on and not _dc.auto_on, "스킵을 켜면 자동이 꺼짐")
	_dc.stop_skip()
	_check(not _dc.skip_on and not _dc.auto_on and changes[0] == 4, "stop_skip 은 스킵을 끔")
	_dc.stop_skip()
	_check(changes[0] == 4, "이미 꺼져 있으면 stop_skip 은 신호를 내지 않음")
	_dc.toggle_auto()
	_dc.stop_skip()
	_check(_dc.auto_on, "stop_skip 은 자동을 끄지 않음")
	_dc.reset()
	_check(not _dc.auto_on and not _dc.skip_on, "reset 은 둘 다 끔")

	for i in 250:
		_dc.add_line("주인공", "줄 %d" % i, Color.WHITE)
	_check(_dc.log.size() == _dc.MAX_LOG and _dc.MAX_LOG == 200, "기록은 200개까지 (%d)" % _dc.log.size())
	_check(_dc.log[0]["text"] == "줄 50" and _dc.log.back()["text"] == "줄 249", "넘치면 오래된 것부터 버림 (첫 %s, 끝 %s)" % [_dc.log[0]["text"], _dc.log.back()["text"]])
	_dc.add_choice("고른 것")
	_check(_dc.log.back()["kind"] == "choice" and _dc.log.back()["text"] == "고른 것" and _dc.log.size() == 200, "선택지도 같은 기록에 들어가고 상한을 지킴")
	_dc.reset()
	_check(_dc.log.is_empty(), "reset 은 기록을 비움")
	_dc.mode_changed.disconnect(on_changed)


# --- 2. 스킵으로 씬 1 → 씬 4 선택지 ---

func _test_skip_to_scene4() -> void:
	print("[스킵: 씬 1 → 씬 4 선택지 (입력 없음)]")
	_dc.reset()
	_gs.start_new_game()
	var visited: Array = []
	var on_added := func(node: Node):
		if node.get_parent() == root and String(node.scene_file_path) != "":
			visited.append(String(node.scene_file_path))
	node_added.connect(on_added)
	_dc.toggle_skip()
	var started := Time.get_ticks_msec()
	change_scene_to_file(SCENE1_PATH)
	var reached: bool = await _until(func():
		var player := _player()
		return current_scene != null and current_scene.scene_file_path == SCENE4_PATH and player != null and player.is_choosing)
	var elapsed := (Time.get_ticks_msec() - started) / 1000.0
	node_added.disconnect(on_added)
	print("    스킵으로 씬 1 → 씬 4 선택지까지 걸린 실제 시간: %.1f초" % elapsed)
	_check(reached, "씬 4 의 선택지까지 도착")
	_check(visited.slice(0, 4) == [SCENE1_PATH, SCENE2_PATH, SCENE3_PATH, SCENE4_PATH], "씬 1 → 2 → 3 → 4 순서로 이어짐 (%s)" % [visited])
	_check(not _dc.skip_on, "선택지에서 스킵이 꺼짐")
	_check(_dc.log.size() > 20 and _dc.log.all(func(e): return e["kind"] == "line"), "지나간 대사가 기록에 쌓임 (%d줄)" % _dc.log.size())
	_check(String(_dc.log[0]["text"]).contains("꿈") and String(_dc.log.back()["text"]).contains("은별이는 어디로"), "기록 처음은 씬 1 첫 대사, 끝은 씬 4 마지막 대사")
	if not reached:
		return
	var player := _player()
	var before: int = _dc.log.size()
	await _real(0.5)
	_check(player.is_choosing and _dc.log.size() == before, "선택지에서 멈춰 있고 더 넘어가지 않음")
	await _until(func(): return player.choice_container.modulate.a >= 0.99)
	_click(player.choice_buttons[0].get_global_rect().get_center())
	await _wait_scene(SCENE41_PATH)
	await _until(func(): return _dc.log.back()["kind"] == "choice" or _dc.log.size() > before + 1)
	var choice_index := -1
	for i in _dc.log.size():
		if _dc.log[i]["kind"] == "choice":
			choice_index = i
	_check(choice_index == before and String(_dc.log[choice_index]["text"]).contains("댄스부"), "고른 선택지가 기록에 그 자리에 들어감 ([#goto] 선택지, 씬을 바꾸기 전)")
	_check(String(_dc.log[0]["text"]).contains("꿈") and _dc.log.size() > before, "씬이 바뀌어도 기록이 남음")
	_check(not _dc.skip_on, "고른 뒤에도 스킵은 꺼진 채")


# --- 3. 버튼 줄 모양 ---

func _test_bar_layout() -> void:
	print("[버튼 줄: 겹치지 않음, 대화창을 따라 나타남]")
	var player := _extract_player(LOOP_PATH, "DialoguePlayer")
	await process_frame
	await process_frame
	_check(not player.control_bar.is_visible_in_tree(), "대화창이 안 보일 때는 버튼 줄도 안 보임")
	player.play(_resource, "four")
	await _wait_for_choices(player)
	await process_frame
	await process_frame
	var bar: Rect2 = player.control_bar.get_global_rect()
	_check(player.control_bar.is_visible_in_tree(), "대화창이 보이면 버튼 줄도 보임")
	_check(player.control_bar.get_child_count() == 3 and ["기록", "자동", "스킵"] == [player.log_button.text, player.auto_button.text, player.skip_button.text], "버튼은 기록·자동·스킵")
	var rects: Array = [player.log_button.get_global_rect(), player.auto_button.get_global_rect(), player.skip_button.get_global_rect()]
	_check(rects.all(func(r): return bar.encloses(r)), "버튼이 버튼 줄 안에 있음")
	_check(not rects[0].intersects(rects[1]) and not rects[1].intersects(rects[2]) and rects[0].end.x <= rects[1].position.x and rects[1].end.x <= rects[2].position.x, "버튼끼리 겹치지 않고 기록·자동·스킵 순서")
	var name_rect: Rect2 = player.character_name_label.get_global_rect()
	var text_rect: Rect2 = player.text_label.get_global_rect()
	_check(not bar.intersects(name_rect), "이름표와 겹치지 않음 (%s / %s)" % [bar, name_rect])
	_check(not bar.intersects(text_rect), "대사 영역과 겹치지 않음 (%s / %s)" % [bar, text_rect])
	var shown: Array = player.choice_buttons.filter(func(b): return b.visible)
	_check(shown.size() == 4, "선택지 4개가 보임")
	_check(shown.all(func(b): return not bar.intersects(b.get_global_rect())), "선택지 4개와 겹치지 않음")
	var box_rect: Rect2 = player.dialogue_box.get_global_rect()
	_check(box_rect.encloses(bar), "버튼 줄이 대화창 안에 있음")
	_check(bar.end.x <= text_rect.end.x + 0.5 and Rect2(Vector2.ZERO, Vector2(1920, 1080)).encloses(bar), "오른쪽 끝이 대사 영역 끝에 맞고 화면 안 (%s)" % bar)
	_click(shown[0].get_global_rect().get_center())
	await _wait_for_end(player)
	await _until(func(): return not player.control_bar.is_visible_in_tree())
	_check(not player.control_bar.is_visible_in_tree(), "장면이 끝나 대화창이 내려가면 버튼 줄도 사라짐")
	player.queue_free()
	await process_frame


# --- 4. 버튼 클릭·단축키 ---

func _test_buttons_and_keys() -> void:
	print("[버튼 클릭·단축키가 대사를 넘기지 않음]")
	_dc.reset()
	var player := _extract_player(LOOP_PATH, "DialoguePlayer")
	player.typing_speed = 0.001
	await process_frame
	player.play(_resource, "many")
	await _until(func(): return player.is_active and not player.is_transitioning and not player.is_animating and player.control_bar.is_visible_in_tree())
	await process_frame
	var line: Variant = player.current_line
	var count: int = _dc.log.size()

	# 클릭 하나, 처리 직후(프레임이 지나기 전)에 본다
	_click(player.skip_button.get_global_rect().get_center())
	_check(_dc.skip_on and not player.is_transitioning and player.current_line == line and _dc.log.size() == count, "스킵 버튼 클릭: 스킵이 켜지고 대사는 넘어가지 않음")
	_click(player.skip_button.get_global_rect().get_center())
	_check(not _dc.skip_on and not player.is_transitioning and player.current_line == line, "스킵 중 스킵 버튼을 누르면 한 번만 바뀌어 꺼짐 (두 번 바뀌지 않음)")
	_click(player.auto_button.get_global_rect().get_center())
	_check(_dc.auto_on and not player.is_transitioning and player.current_line == line, "자동 버튼 클릭: 자동이 켜지고 대사는 넘어가지 않음")
	_click(player.auto_button.get_global_rect().get_center())
	_check(not _dc.auto_on and player.current_line == line, "자동 버튼을 다시 누르면 꺼짐")
	_click(player.auto_button.get_global_rect().get_center())
	_click(player.skip_button.get_global_rect().get_center())
	_check(_dc.skip_on and not _dc.auto_on, "자동 중 스킵 버튼: 스킵만 켜짐")
	_click(player.skip_button.get_global_rect().get_center())
	_check(not _dc.skip_on and not _dc.auto_on and player.current_line == line, "다시 눌러 끔")
	# 버튼 줄의 버튼 사이 틈을 눌러도 대사는 넘어가지 않는다
	var gap_x: float = (player.log_button.get_global_rect().end.x + player.auto_button.get_global_rect().position.x) / 2.0
	_click(Vector2(gap_x, player.control_bar.get_global_rect().get_center().y))
	_check(not player.is_transitioning and player.current_line == line, "버튼 줄 안의 틈을 눌러도 대사는 넘어가지 않음")

	_click(player.log_button.get_global_rect().get_center())
	_check(_pm.get_state() == "log" and paused and player.current_line == line, "기록 버튼 클릭: 기록 화면이 열리고 대사는 넘어가지 않음")
	await _press_cancel()
	_check(_pm.get_state() == "" and not paused and player.current_line == line, "ESC 로 닫으면 같은 대사")

	# 단축키 (물리 키 기준: 한글 입력 상태에서도 된다)
	_key(KEY_A)
	_check(_dc.auto_on and not player.is_transitioning and player.current_line == line, "A: 자동이 켜지고 대사는 넘어가지 않음")
	_key(KEY_A)
	_check(not _dc.auto_on, "A 한 번 더: 꺼짐")
	_key(KEY_S)
	_check(_dc.skip_on and not player.is_transitioning and player.current_line == line, "S: 스킵이 켜지고 대사는 넘어가지 않음")
	_key(KEY_S)
	_check(not _dc.skip_on, "S 한 번 더: 꺼짐")
	_key(KEY_S, true, false, 0x3145)
	_check(_dc.skip_on, "한글 입력 상태(keycode 없음, 'ㅅ')에서도 물리 S 키로 스킵이 켜짐")
	_key(KEY_S)
	_key(KEY_A, true, false, 0x3141)
	_check(_dc.auto_on and not _dc.skip_on, "한글 입력 상태의 물리 A 키로 자동이 켜짐")
	_key(KEY_A)
	_key(KEY_A, true, true)
	_check(not _dc.auto_on, "키를 누르고 있어서 반복되는(echo) 입력은 무시함")
	_key(KEY_L, true, false, 0x3139)
	_check(_pm.get_state() == "log" and paused and player.current_line == line, "한글 입력 상태의 물리 L 키로 기록 화면이 열림, 대사는 그대로")
	await _press_cancel()
	_check(_pm.get_state() == "" and not paused, "ESC 로 닫힘")
	_key(KEY_L)
	_check(_pm.get_state() == "log", "L: 기록 화면이 열림")
	_key(KEY_L)
	_check(_pm.get_state() == "" and not paused and player.current_line == line, "열려 있는 동안 L 은 닫기 (열린 직후의 같은 입력이 곧바로 닫지 않음)")
	_key(KEY_L, false)
	_check(_pm.get_state() == "" and not _dc.auto_on and not _dc.skip_on, "키를 뗄 때는 아무 일도 없음")
	player.queue_free()
	await process_frame
	_key(KEY_S)
	_check(not _dc.skip_on, "재생 중이 아닐 때 S 는 동작하지 않음")


# --- 5. 스킵 중 클릭·Enter ---

func _test_skip_input() -> void:
	print("[스킵 중 클릭·Enter 는 스킵만 끔]")
	_dc.reset()
	var player := _extract_player(LOOP_PATH, "DialoguePlayer")
	player.typing_speed = 0.001
	await process_frame
	player.play(_resource, "many")
	await _until(func(): return player.is_active and not player.is_transitioning and not player.is_animating)
	var line: Variant = player.current_line
	var count: int = _dc.log.size()
	_dc.skip_on = true
	_click(Vector2(960, 300))
	_check(not _dc.skip_on and not player.is_transitioning and player.current_line == line and _dc.log.size() == count, "클릭: 스킵이 꺼지고 그 클릭은 대사를 넘기지 않음")
	_dc.skip_on = true
	_push_action("ui_accept")
	_check(not _dc.skip_on and not player.is_transitioning and player.current_line == line and _dc.log.size() == count, "Enter: 스킵이 꺼지고 그 입력은 대사를 넘기지 않음")
	_dc.skip_on = true
	player.is_transitioning = true
	_click(Vector2(960, 300))
	player.is_transitioning = false
	_check(not _dc.skip_on, "줄이 전환되는 중의 클릭도 스킵을 끔 (전환 guard 보다 먼저 검사)")
	_push_action("ui_accept")
	await _until(func(): return _dc.log.size() == count + 1)
	_check(_dc.log.size() == count + 1, "스킵이 꺼진 뒤의 Enter 는 예전처럼 한 줄 넘김")
	player.queue_free()
	await process_frame

	# 실제 스킵 도중에 클릭: 실제 시간으로 흐르게 두고 그 줄에서 멈춘다
	Engine.time_scale = 1.0
	player = _extract_player(LOOP_PATH, "DialoguePlayer")
	await process_frame
	_dc.toggle_skip()
	player.play(_resource, "many")
	await _until(func(): return _dc.log.size() >= 3)
	_click(Vector2(960, 300))
	var at_click: int = _dc.log.size()
	await _real(1.0)
	_check(not _dc.skip_on and player.is_playing and _dc.log.size() <= at_click + 1 and _dc.log.size() < 12, "스킵 도중 클릭하면 그 줄 근처에서 멈춤 (클릭 때 %d줄, 1초 뒤 %d줄)" % [at_click, _dc.log.size()])
	player.queue_free()
	await process_frame
	Engine.time_scale = TIME_SCALE

	# 스킵으로 [#blackout] 대사를 지나도 embedded 재생기는 끝까지 간다
	player = _extract_player(LOOP_PATH, "DialoguePlayer")
	await process_frame
	_dc.reset()
	_dc.toggle_skip()
	player.play(_resource, "flash")
	await _until(func(): return not player.is_playing)
	_check(not player.is_playing and player.black_screen == null and _dc.log.size() == 3, "스킵으로 [#blackout] 장면도 끝까지 지남 (검은 화면 없는 embedded)")
	player.queue_free()
	await process_frame
	_dc.reset()

	# 타이핑 트윈의 finished 가 줄이 넘어간 뒤에 늦게 불려도 다음 줄의 상태를 망가뜨리지 않는다
	player = _extract_player(LOOP_PATH, "DialoguePlayer")
	player.typing_speed = 0.001
	await process_frame
	player.play(_resource, "many")
	await _until(func(): return player.is_active and not player.is_transitioning and not player.is_animating)
	var stale_tween: Tween = player.type_tween
	player.typing_speed = 5.0
	_push_action("ui_accept")
	await _until(func(): return player.is_animating and not player.is_transitioning and player.current_line.text == "줄 2")
	_check(player.is_animating and not player.next_indicator.visible, "다음 줄이 타이핑 중 (줄 2)")
	stale_tween.emit_signal("finished")
	_check(player.is_animating and not player.next_indicator.visible, "지난 줄의 늦은 finished 콜백이 다음 줄의 상태(타이핑 중, ▼ 없음)를 건드리지 않음")
	player.queue_free()
	await process_frame


# --- 6. 자동 ---

func _test_auto() -> void:
	print("[자동 넘김]")
	_dc.reset()
	var player := _extract_player(LOOP_PATH, "DialoguePlayer")
	await process_frame
	_dc.toggle_auto()
	player.play(_resource, "auto")
	await _wait_until_choosing_no_input(player)
	_check(player.is_choosing and _dc.auto_on, "자동으로 입력 없이 선택지까지 감 (자동은 켜진 채)")
	_check(_dc.log.map(func(e): return e["text"]) == ["첫째 줄", "둘째 줄", "질문"], "기록: 선택지 전까지의 대사 (%s)" % [_dc.log.map(func(e): return e["text"])])
	var count: int = _dc.log.size()
	await _real(1.5)
	_check(player.is_choosing and _dc.log.size() == count, "선택지에서는 기다림 (고르지 않으면 넘어가지 않음)")
	await _until(func(): return player.choice_container.modulate.a >= 0.99)
	_click(player.choice_buttons[1].get_global_rect().get_center())
	await _until(func(): return not player.is_playing)
	_check(not player.is_playing, "고른 뒤 자동이 이어져 장면 끝까지 감")
	var entries: Array = _dc.log.map(func(e): return [e["kind"], e["text"]])
	_check(entries == [["line", "첫째 줄"], ["line", "둘째 줄"], ["line", "질문"], ["choice", "나"], ["line", "나를 골랐다"], ["line", "마지막 줄"]], "기록: 대사와 고른 선택지가 순서대로 (%s)" % [entries])
	_check(_dc.log[1]["character"] == "은별" and _dc.log[1]["color"] == player.NAME_COLORS["은별"] and _dc.log[3]["color"] == PINK, "기록에 화자 이름과 색이 들어 있음")
	player.queue_free()
	await process_frame

	# 일시정지 중에는 넘어가지 않는다
	_dc.reset()
	player = _extract_player(LOOP_PATH, "DialoguePlayer")
	await process_frame
	_dc.toggle_auto()
	player.play(_resource, "auto")
	await _until(func(): return _dc.log.size() >= 1)
	_pm.open_menu()
	_check(paused and _pm.get_state() == "main", "일시정지 메뉴가 열림")
	var paused_count: int = _dc.log.size()
	await _real(2.0)
	_check(_dc.log.size() == paused_count, "일시정지 중에는 자동이 넘기지 않음 (%d줄 그대로)" % paused_count)
	_pm.resume()
	await _until(func(): return _dc.log.size() > paused_count)
	_check(_dc.log.size() > paused_count, "메뉴를 닫으면 다시 이어짐")
	_dc.reset()
	player.queue_free()
	await process_frame


# --- 7. 스킵한 결과가 직접 넘긴 것과 같음 ---

func _test_skip_equals_manual() -> void:
	print("[스킵한 호감도·플래그가 직접 넘긴 것과 같음]")
	var weekday_scenes: Array = [
		["res://dialogue/weekday/events.dialogue", "arrive_mon"],
		["res://dialogue/weekday/events.dialogue", "class_wed"],
		["res://dialogue/weekday/events.dialogue", "lunch_thu"],
		["res://dialogue/weekday/actions.dialogue", "lunch_eunbyeol"],
		["res://dialogue/weekday/actions.dialogue", "after_library_eunbyeol"],
	]
	var manual: Dictionary = await _run_weekday_scenes(weekday_scenes, false)
	var skipped: Dictionary = await _run_weekday_scenes(weekday_scenes, true)
	_check(manual["state"] == skipped["state"], "평일 장면 5개: 스킵한 상태가 직접 넘긴 것과 같음 (%s / %s)" % [skipped["state"], manual["state"]])
	_check(int(manual["state"]["affection"]["eunbyeol"]) == 30 + 2 + 3 + 3 + 5 and bool(manual["state"]["flags"].get("weekday_loop_started", false)), "그 상태에 호감도·플래그 변화가 실제로 들어 있음 (은별 %s)" % manual["state"]["affection"]["eunbyeol"])
	_check(skipped["inputs"] == 0 and manual["inputs"] > 0, "스킵 쪽은 입력을 하나도 넣지 않음 (직접 쪽 Enter %d번)" % manual["inputs"])
	_check(manual["log"] == skipped["log"], "기록도 같음 (%d줄)" % skipped["log"].size())

	var date_manual: Dictionary = await _run_date(false)
	var date_skipped: Dictionary = await _run_date(true)
	_check(date_manual["state"] == date_skipped["state"], "데이트 장면(선택지 3번 포함): 스킵한 상태가 직접 넘긴 것과 같음 (%s / %s)" % [date_skipped["state"], date_manual["state"]])
	_check(date_manual["state"]["flags"].get("date_result_eunbyeol", "") == "success" and int(date_manual["state"]["affection"]["eunbyeol"]) == 30 + 5 + 3 + 3 + 15, "데이트가 실제로 성공까지 진행됨 (호감도 %s)" % date_manual["state"]["affection"]["eunbyeol"])
	_check(date_skipped["inputs"] == 3 and date_skipped["choices"] == 3 and date_skipped["log"] == date_manual["log"], "스킵 쪽 입력은 선택지 클릭 3번뿐이고 기록은 같음 (입력 %d)" % date_skipped["inputs"])
	_dc.reset()


## 평일 장면들을 차례로 재생한다. use_skip 이면 입력을 넣지 않고 스킵에 맡긴다. 마지막 GameState 와 기록, 넣은 입력 수를 돌려준다.
func _run_weekday_scenes(scenes: Array, use_skip: bool) -> Dictionary:
	_gs.start_new_game()
	_dc.reset()
	var inputs := 0
	var player := _extract_player(LOOP_PATH, "DialoguePlayer")
	await process_frame
	for entry in scenes:
		if use_skip and not _dc.skip_on:
			_dc.toggle_skip()
		player.play(load(entry[0]), entry[1])
		var start := Time.get_ticks_msec()
		while player.is_playing and Time.get_ticks_msec() - start < TIMEOUT_MSEC:
			if not use_skip and player.is_active and not player.is_transitioning and not player.is_choosing:
				_press_enter()
				inputs += 1
			await _real(0.02)
	var result := {"state": _gs.to_dict(), "log": _dc.log.duplicate(true), "inputs": inputs}
	player.queue_free()
	await process_frame
	_dc.reset()
	return result


## 데이트 대본(선택지 3번)을 재생한다. 선택지는 항상 첫째를 클릭하고, 스킵 쪽은 고른 뒤 스킵을 다시 켠다.
func _run_date(use_skip: bool) -> Dictionary:
	_gs.start_new_game()
	_dc.reset()
	var inputs := 0
	var choices := 0
	var player := _extract_player(WEEKEND_PATH, "DialoguePlayer")
	player.extra_game_states = [DateState.new()]
	await process_frame
	if use_skip:
		_dc.toggle_skip()
	player.play(load("res://dialogue/weekend/date_eunbyeol.dialogue"), "start")
	var start := Time.get_ticks_msec()
	while player.is_playing and Time.get_ticks_msec() - start < TIMEOUT_MSEC:
		if player.is_choosing:
			if player.choice_container.modulate.a >= 0.99 and player.offered_responses.size() > 0:
				_click(player.choice_buttons[0].get_global_rect().get_center())
				choices += 1
				inputs += 1
				if use_skip:
					_dc.toggle_skip()
		elif not use_skip and player.is_active and not player.is_transitioning:
			_press_enter()
			inputs += 1
		await _real(0.02)
	var result := {"state": _gs.to_dict(), "log": _dc.log.duplicate(true), "inputs": inputs, "choices": choices}
	player.queue_free()
	await process_frame
	_dc.reset()
	return result


# --- 8. 스킵이 꺼지는 곳 ---

func _test_stop_points() -> void:
	print("[스킵이 꺼지는 곳]")
	_dc.reset()
	# 선택지
	var player := _extract_player(LOOP_PATH, "DialoguePlayer")
	await process_frame
	_dc.toggle_skip()
	player.play(_resource, "four")
	await _until(func(): return player.is_choosing)
	_check(player.is_choosing and not _dc.skip_on, "선택지에서 스킵이 꺼짐")
	player.queue_free()
	await process_frame
	_dc.reset()

	# 행동 메뉴
	var holder: Node = (load(LOOP_PATH) as PackedScene).instantiate()
	var menu: Control = holder.get_node("ActionMenu")
	menu.get_parent().remove_child(menu)
	holder.free()
	root.add_child(menu)
	_dc.toggle_skip()
	menu.choose(["하나", "둘"], "무엇을 할까?")
	_check(not _dc.skip_on, "행동 메뉴에서 스킵이 꺼짐")
	menu.queue_free()
	await process_frame

	# 휴대폰 DM
	var dm: Control = (load("res://scenes/phone_dm.tscn") as PackedScene).instantiate()
	root.add_child(dm)
	_dc.toggle_skip()
	dm.open(load("res://dialogue/weekend/dm_eunbyeol.dialogue"), "friday_appointment", "은별")
	_check(not _dc.skip_on, "휴대폰 DM 을 열면 스킵이 꺼짐")
	dm.queue_free()
	await process_frame

	# 주말 정리·엔딩 카드: 씬이 시작하자마자(첫 await 전) 그 함수를 직접 부른다
	var weekend: Node = (load(WEEKEND_PATH) as PackedScene).instantiate()
	root.add_child(weekend)
	_dc.toggle_skip()
	weekend._show_summary()
	_check(not _dc.skip_on, "주말 정리 화면에서 스킵이 꺼짐")
	weekend.queue_free()
	await process_frame
	await process_frame
	var ending: Node = (load(ENDING_PATH) as PackedScene).instantiate()
	root.add_child(ending)
	_dc.toggle_skip()
	ending.result = "bad"
	ending._show_card({"name": "테스트"})
	_check(not _dc.skip_on, "엔딩 카드에서 스킵이 꺼짐")
	ending.queue_free()
	await process_frame
	await process_frame
	_dc.reset()
	paused = false


# --- 9. 기록 화면 ---

func _test_log_screen() -> void:
	print("[기록 화면]")
	_dc.reset()
	var view: Control = _pm.dialogue_log
	_pm.open_log()
	_check(_pm.get_state() == "log" and paused and view.visible and not _pm.main_panel.visible, "기록 화면이 열리고 게임이 멈춤 (메뉴는 거치지 않음)")
	_check(view.empty_label.visible and view.empty_label.text == "아직 대화가 없습니다" and not view.scroll.visible, "비어 있으면 '아직 대화가 없습니다'")
	await _press_cancel()
	_check(_pm.get_state() == "" and not paused and not view.visible and not _pm.main_panel.visible, "ESC: 메뉴를 거치지 않고 바로 게임으로")

	_dc.add_line("주인공", "[b]굵게[/b] 글자", Color("9cc8f0"))
	_dc.add_line("은별", "두 번째 대사", Color("ffb3cb"))
	_dc.add_choice("고른 선택지")
	_dc.add_line("", "(이름 없는 줄)", Color("e6e1ea"))
	_dc.toggle_skip()
	_pm.open_log()
	_check(not _dc.skip_on, "열 때 스킵이 꺼짐")
	await process_frame
	var rows: Array = view.entries.get_children()
	_check(rows.size() == 4 and not view.empty_label.visible and view.scroll.visible, "항목 4개가 순서대로 있음")
	var names: Array = rows.map(func(r): return r.get_child(0).text)
	var texts: Array = rows.map(func(r): return r.get_child(1).get_parsed_text())
	_check(names == ["주인공", "은별", "선택", ""] and texts == ["굵게 글자", "두 번째 대사", "고른 선택지", "(이름 없는 줄)"], "화자 이름과 대사가 순서대로 (bbcode 는 해석됨) %s %s" % [names, texts])
	_check(rows[2].get_child(0).get_theme_color("font_color") == PINK and rows[1].get_child(0).get_theme_color("font_color") == Color("ffb3cb"), "고른 선택지는 분홍색 '선택', 화자 이름은 화자 색")
	_check(not rows[0].get_global_rect().intersects(rows[1].get_global_rect()) and rows[0].get_global_rect().position.y < rows[1].get_global_rect().position.y, "줄이 겹치지 않고 위에서 아래로")
	var panel_rect: Rect2 = view.get_node("Panel").get_global_rect()
	_check(Rect2(Vector2.ZERO, Vector2(1920, 1080)).encloses(panel_rect) and view.close_button.get_global_rect().end.y <= panel_rect.end.y, "기록 화면이 화면 안 (%s)" % panel_rect)
	# 닫기 세 가지: L, "닫기" 버튼, Enter(닫기 버튼에 포커스)
	_key(KEY_L)
	_check(_pm.get_state() == "" and not paused, "L 로 닫힘")
	_pm.open_log()
	await process_frame
	_click(view.close_button.get_global_rect().get_center())
	await process_frame
	_check(_pm.get_state() == "" and not paused, "닫기 버튼으로 닫힘")
	_pm.open_log()
	await process_frame
	_check(view.close_button.has_focus(), "열면 '닫기'에 포커스")
	_push_action("ui_accept", true)
	await process_frame
	_check(_pm.get_state() == "" and not paused, "Enter 로 닫힘")

	# 닫는 입력이 대사를 넘기지 않는다
	var player := _extract_player(LOOP_PATH, "DialoguePlayer")
	player.typing_speed = 0.001
	await process_frame
	player.play(_resource, "many")
	await _until(func(): return player.is_active and not player.is_transitioning and not player.is_animating)
	var line: Variant = player.current_line
	for how in ["esc", "close_click", "enter", "l"]:
		_pm.open_log()
		await process_frame
		match how:
			"esc":
				await _press_cancel()
			"close_click":
				_click(view.close_button.get_global_rect().get_center())
			"enter":
				_push_action("ui_accept", true)
			"l":
				_key(KEY_L)
		await process_frame
		await process_frame
		_check(_pm.get_state() == "" and not paused and player.current_line == line and not player.is_transitioning, "%s 로 닫는 입력이 대사를 넘기지 않음" % how)
	player.queue_free()
	await process_frame

	# 길어서 스크롤
	_dc.reset()
	for i in 60:
		_dc.add_line("주인공", "긴 기록 줄 %d" % i, Color.WHITE)
	_pm.open_log()
	await _real(0.3)
	var bar: ScrollBar = view.scroll.get_v_scroll_bar()
	_check(bar.max_value > bar.page, "60줄은 스크롤이 필요함 (범위 %.0f / 보이는 %.0f)" % [bar.max_value, bar.page])
	_check(view.scroll.scroll_vertical >= bar.max_value - bar.page - 2.0, "열면 맨 아래(가장 최근 대사)로 내려가 있음 (%d / %.0f)" % [view.scroll.scroll_vertical, bar.max_value - bar.page])
	var bottom: int = view.scroll.scroll_vertical
	_key(KEY_UP)
	_check(view.scroll.scroll_vertical == bottom - view.LINE_STEP, "위 키: 한 단계 올라감")
	_key(KEY_PAGEUP)
	_check(view.scroll.scroll_vertical < bottom - view.LINE_STEP - int(bar.page) + 2, "PageUp: 한 화면 올라감")
	_key(KEY_PAGEDOWN)
	_key(KEY_DOWN)
	_check(view.scroll.scroll_vertical <= bottom and view.scroll.scroll_vertical >= bottom - 2, "PageDown·아래 키로 다시 내려옴")
	_wheel(MOUSE_BUTTON_WHEEL_UP, view.scroll.get_global_rect().get_center())
	await process_frame
	var wheel_pos: int = view.scroll.scroll_vertical
	_check(wheel_pos < bottom, "마우스 휠로 올라감")
	# 올려 본 뒤에는 범위가 바뀌어도 끌어내리지 않는다
	var extra := Label.new()
	extra.text = "추가 줄"
	extra.custom_minimum_size.y = 200
	view.entries.add_child(extra)
	await _real(0.3)
	_check(view.scroll.scroll_vertical == wheel_pos, "올려 본 뒤에는 스크롤 범위가 늦게 바뀌어도 끌어내리지 않음 (%d → %d)" % [wheel_pos, view.scroll.scroll_vertical])
	await _press_cancel()
	_pm.open_log()
	await _real(0.3)
	_check(view.scroll.scroll_vertical >= bar.max_value - bar.page - 2.0, "다시 열면 또 맨 아래")
	await _press_cancel()
	_dc.reset()
	paused = false


# --- 10. 타이틀·불러오기 ---

func _test_reset() -> void:
	print("[타이틀로 가거나 불러오면 비워짐]")
	_dc.reset()
	_gs.start_new_game()
	change_scene_to_file(SCENE5_PATH)
	await _wait_scene(SCENE5_PATH)
	await _until(func(): return _sm.has_checkpoint() and not root.get_node("SoundManager").is_changing_scene())
	_dc.add_line("주인공", "저장 전 대사", Color.WHITE)
	_check(_sm.save_to_slot("slot_1"), "슬롯 1 에 저장")
	_dc.add_line("주인공", "저장 뒤 대사", Color.WHITE)
	_dc.toggle_skip()
	_check(_sm.load_from_slot("slot_1"), "슬롯 1 을 불러옴")
	_check(_dc.log.is_empty() and not _dc.skip_on and not _dc.auto_on, "불러오면 기록이 비고 스킵·자동이 꺼짐")
	await _wait_scene(SCENE5_PATH)
	await _real(0.3)
	_dc.add_line("주인공", "다시 쌓인 대사", Color.WHITE)
	_dc.toggle_auto()
	change_scene_to_file(TITLE_PATH)
	await _wait_scene(TITLE_PATH)
	await process_frame
	_check(_dc.log.is_empty() and not _dc.skip_on and not _dc.auto_on, "타이틀로 가면 기록이 비고 스킵·자동이 꺼짐")


# --- 11. 알람을 기다리는 중에 불러오기 ---

func _test_load_during_alarm() -> void:
	print("[씬 1 알람을 기다리는 중에 불러오면 옛 재생기가 대본을 시작하지 않음]")
	Engine.time_scale = 1.0
	_dc.reset()
	_gs.start_new_game()
	change_scene_to_file(SCENE5_PATH)
	await _wait_scene(SCENE5_PATH)
	await _until(func(): return _sm.has_checkpoint() and not root.get_node("SoundManager").is_changing_scene())
	_check(_sm.save_to_slot("slot_1"), "슬롯 1 에 저장 (씬 5)")
	_dc.reset()
	change_scene_to_file(SCENE1_PATH)
	await _wait_scene(SCENE1_PATH)
	var old_player := _player()
	# 검은 화면이 걷히는 1.5초 뒤부터 알람을 기다린다. 대사는 아직 시작 전이다
	await _real(2.0)
	_check(is_instance_valid(old_player) and not old_player.is_playing and _dc.log.is_empty(), "알람을 기다리는 중: 아직 대사 시작 전")
	_check(_sm.load_from_slot("slot_1"), "그 상태에서 슬롯 1(씬 5)을 불러옴")
	await _wait_scene(SCENE5_PATH)
	await _real(1.0)
	_check(not is_instance_valid(old_player) or not old_player.is_playing, "옛 재생기는 대본을 시작하지 않음")
	_check(_dc.log.all(func(e): return not String(e["text"]).contains("꿈")), "기록에 씬 1 의 대사가 없음 (%d줄)" % _dc.log.size())
	_dc.reset()
	Engine.time_scale = TIME_SCALE


# --- 도구 ---

func _leave_scene() -> void:
	if current_scene:
		current_scene.queue_free()
		current_scene = null
	paused = false
	_sm.clear_checkpoint()
	_dc.reset()


func _real(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _until(condition: Callable) -> bool:
	var start := Time.get_ticks_msec()
	while not condition.call():
		if Time.get_ticks_msec() - start > TIMEOUT_MSEC:
			_check(false, "제한 시간 안에 조건에 도달")
			return false
		await _real(0.02)
	return true


func _wait_scene(path: String) -> void:
	await _until(func(): return current_scene != null and current_scene.scene_file_path == path)


## 현재 씬의 대사 재생기. 본편은 ParallaxLayer/CanvasLayer/Control
func _player() -> Control:
	if current_scene == null:
		return null
	var node := current_scene.get_node_or_null(MAIN_PLAYER_PATH)
	return node if node != null and "is_choosing" in node else null


## 씬에서 재생기만 떼어 루트에 붙인다. 본편 씬의 재생기는 자동 시작하지 않도록 embedded 로 바꾼다.
func _extract_player(scene_path: String, player_path: String) -> Control:
	var holder: Node = (load(scene_path) as PackedScene).instantiate()
	var player: Control = holder.get_node(player_path)
	player.embedded = true
	player.get_parent().remove_child(player)
	holder.free()
	root.add_child(player)
	return player


## 입력 없이(질문 줄을 넘기는 Enter 도 없이) 선택지가 다 나올 때까지 기다린다.
func _wait_until_choosing_no_input(player: Control) -> void:
	await _until(func(): return player.is_choosing and player.choice_container.modulate.a >= 0.99)


func _wait_for_choices(player: Control) -> void:
	var start := Time.get_ticks_msec()
	while not (player.is_choosing and player.choice_container.modulate.a >= 0.99) and Time.get_ticks_msec() - start < 20000:
		if player.is_active and not player.is_transitioning and not player.is_choosing:
			_press_enter()
		await _real(0.05)


func _wait_for_end(player: Control) -> void:
	var start := Time.get_ticks_msec()
	while player.is_playing and Time.get_ticks_msec() - start < 20000:
		if player.is_active and not player.is_transitioning and not player.is_choosing:
			_press_enter()
		await _real(0.05)


func _press_enter() -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = "ui_accept"
		event.pressed = pressed
		Input.parse_input_event(event)


## 입력을 바로 처리시키는 액션 입력. 버튼을 키로 누르려면 뗌까지 보내야 한다 (release = true)
func _push_action(action: String, release: bool = false) -> void:
	for pressed in ([true, false] if release else [true]):
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		root.push_input(event, true)


func _press_cancel() -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = "ui_cancel"
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame


## 물리 키 입력. unicode 가 0 이 아니면 한글 입력 상태처럼 keycode 는 비우고 글자만 채운다. 바로 처리된다.
func _key(physical: Key, pressed: bool = true, echo: bool = false, unicode: int = 0) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = physical
	event.keycode = KEY_NONE if unicode != 0 else physical
	event.unicode = unicode
	event.pressed = pressed
	event.echo = echo
	root.push_input(event, true)


func _wheel(button: MouseButton, position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	root.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = position
		event.global_position = position
		root.push_input(event, true)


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
	Engine.time_scale = 1.0
	_dc.reset()
	await SaveSandbox.cleanup(self)
	print("")
	if _failures == 0:
		print("PASS: %d개 검사 모두 통과" % _checks)
	else:
		printerr("FAIL: %d개 검사 중 %d개 실패" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
