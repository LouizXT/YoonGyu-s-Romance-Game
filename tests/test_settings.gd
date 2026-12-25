extends SceneTree
## 설정 화면(#114) 헤드리스 테스트.
##
## 실행: godot --headless --path . --script tests/test_settings.gd
## 하나라도 실패하면 종료 코드 1로 끝난다.
##
## 1. Settings: 파일이 없으면 기본값·0dB, 바꾸면 그 버스만 바뀜, 0 은 음소거, 범위 맞춤, 같은 값은 저장 안 함
## 2. 파일: 저장 후 다시 읽기, 깨진 파일·잘못된 종류의 값·범위 밖 값, 쓰기 실패
## 3. 일시정지 메뉴: 설정 열기, 키보드·마우스로 값 변경, 보이는 포커스, ESC 로 한 단계씩, 닫는 입력이 대사를 넘기지 않음
## 4. 타이틀: 설정 열고 닫기(게임이 멈추지 않음), 게임 시작을 누른 뒤에는 열리지 않음
##
## 설정 파일은 테스트 전용 경로(user://test_settings.cfg), 저장은 user://test_saves_settings 만 쓰고 끝나면 지운다.
## 헤드리스에서는 창 모드를 바꾸지 않으므로 전체 화면은 값만 확인한다.
## Settings·PauseMenu 등 autoload 는 preload 하지 않고 root.get_node 로 찾는다.

const SaveSandbox = preload("res://tests/save_sandbox.gd")
const TITLE_PATH: String = "res://scenes/title.tscn"
const SCENE5_PATH: String = "res://scenes/scene5.tscn"
const SCENE1_PATH: String = "res://scenes/scene1.tscn"
const TEST_SETTINGS_PATH: String = "user://test_settings.cfg"
const TIMEOUT_MSEC: int = 60000
const DB_TOLERANCE: float = 0.01

var _failures: int = 0
var _checks: int = 0
var _st: Node
var _pm: Node
var _sm: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_st = root.get_node("Settings")
	_pm = root.get_node("PauseMenu")
	_sm = root.get_node("SaveManager")
	SaveSandbox.use(self, "settings")
	_st.settings_path = TEST_SETTINGS_PATH
	_remove_settings_file()

	_test_defaults_and_buses()
	_test_file()
	await _test_pause_menu()
	await _test_title()
	_finish()


# --- 1. Settings 값과 버스 ---

func _test_defaults_and_buses() -> void:
	print("[기본값·버스]")
	_remove_settings_file()
	_st.reload()
	_check(_st.bgm_volume == 100 and _st.sfx_volume == 100 and not _st.fullscreen, "파일이 없으면 기본값 (100, 100, 창)")
	_check(_bus_db("BGM") == 0.0 and _bus_db("SFX") == 0.0 and not _bus_muted("BGM") and not _bus_muted("SFX"), "기본값에서 두 버스는 0dB, 음소거 아님")

	_st.set_bgm_volume(50)
	_check(absf(_bus_db("BGM") - linear_to_db(0.5)) < DB_TOLERANCE and _bus_db("SFX") == 0.0, "배경음악 50: BGM 버스만 바뀜")
	_st.set_sfx_volume(25)
	_check(absf(_bus_db("SFX") - linear_to_db(0.25)) < DB_TOLERANCE and absf(_bus_db("BGM") - linear_to_db(0.5)) < DB_TOLERANCE, "효과음 25: SFX 버스만 바뀜")
	_st.set_bgm_volume(0)
	_check(_bus_muted("BGM") and not _bus_muted("SFX"), "배경음악 0: BGM 만 음소거")
	_check(is_finite(_bus_db("BGM")), "0 으로 내려도 버스 볼륨이 -inf 가 아님")
	_st.set_bgm_volume(5)
	_check(not _bus_muted("BGM") and absf(_bus_db("BGM") - linear_to_db(0.05)) < DB_TOLERANCE, "0 에서 올리면 음소거가 풀리고 그 값이 적용됨")
	_st.set_sfx_volume(0)
	_check(_bus_muted("SFX") and not _bus_muted("BGM"), "효과음 0: SFX 만 음소거")

	_st.set_bgm_volume(150)
	_check(_st.bgm_volume == 100 and _bus_db("BGM") == 0.0, "100 을 넘기면 100 으로 맞춤 (0dB)")
	_st.set_bgm_volume(-20)
	_check(_st.bgm_volume == 0 and _bus_muted("BGM"), "0 보다 작으면 0 으로 맞춤")

	_st.set_fullscreen(true)
	_check(_st.fullscreen, "전체 화면을 켬")
	_st.set_fullscreen(false)
	_check(not _st.fullscreen, "전체 화면을 끔")

	# 같은 값이면 저장하지 않는다
	_st.set_bgm_volume(40)
	_remove_settings_file()
	_st.set_bgm_volume(40)
	_st.set_fullscreen(false)
	_check(not FileAccess.file_exists(TEST_SETTINGS_PATH), "값이 그대로면 파일을 쓰지 않음")
	_st.set_bgm_volume(45)
	_check(FileAccess.file_exists(TEST_SETTINGS_PATH), "값이 바뀌면 파일에 씀")


# --- 2. 파일 ---

func _test_file() -> void:
	print("[설정 파일]")
	_st.set_bgm_volume(35)
	_st.set_sfx_volume(70)
	_st.set_fullscreen(true)
	# 메모리 값과 버스를 일부러 어긋나게 해 두고 파일에서 다시 읽는다
	_st.bgm_volume = 100
	_st.sfx_volume = 100
	_st.fullscreen = false
	AudioServer.set_bus_mute(AudioServer.get_bus_index("BGM"), true)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), 0.0)
	_st.reload()
	_check(_st.bgm_volume == 35 and _st.sfx_volume == 70 and _st.fullscreen, "저장한 값을 다시 읽으면 그대로 (35, 70, 전체 화면)")
	_check(not _bus_muted("BGM") and absf(_bus_db("BGM") - linear_to_db(0.35)) < DB_TOLERANCE and absf(_bus_db("SFX") - linear_to_db(0.7)) < DB_TOLERANCE, "다시 읽으면 버스에도 적용됨")
	_st.set_fullscreen(false)

	var broken_cases: Array = [
		["깨진 파일", "[settings\nbgm_volume = = ="],
		["JSON 같은 글", "{\"bgm_volume\": 10}"],
		["빈 파일", ""],
		["문자열 값", "[settings]\nbgm_volume=\"abc\"\nsfx_volume=\"50\"\nfullscreen=\"yes\"\n"],
		["불 값을 음량에", "[settings]\nbgm_volume=true\nsfx_volume=false\nfullscreen=1\n"],
		["배열·딕셔너리", "[settings]\nbgm_volume=[1, 2]\nsfx_volume={\"a\": 1}\nfullscreen=[true]\n"],
	]
	for case in broken_cases:
		_write_settings_text(case[1])
		_st.reload()
		_check(_st.bgm_volume == 100 and _st.sfx_volume == 100 and not _st.fullscreen and _bus_db("BGM") == 0.0 and not _bus_muted("SFX"), "%s: 기본값으로 시작" % case[0])

	_write_settings_text("[settings]\nbgm_volume=250\nsfx_volume=-30\nfullscreen=true\n")
	_st.reload()
	_check(_st.bgm_volume == 100 and _st.sfx_volume == 0 and _st.fullscreen and _bus_muted("SFX"), "범위 밖 숫자는 0~100 으로 맞춤 (250 → 100, -30 → 0)")
	_write_settings_text("[settings]\nbgm_volume=42.9\nsfx_volume=1e30\n")
	_st.reload()
	_check(_st.bgm_volume == 42 and _st.sfx_volume == 100 and not _st.fullscreen, "소수는 내림, 아주 큰 수는 100")
	_write_settings_text("[settings]\nbgm_volume=60\n")
	_st.reload()
	_check(_st.bgm_volume == 60 and _st.sfx_volume == 100, "빠진 값만 기본값")

	# 쓰기 실패: 경고만 남기고 값은 그대로 쓴다
	_st.settings_path = "user://no_such_folder_114/settings.cfg"
	var saved: bool = _st.save()
	_st.set_bgm_volume(10)
	_check(not saved and _st.bgm_volume == 10 and absf(_bus_db("BGM") - linear_to_db(0.1)) < DB_TOLERANCE, "쓰기에 실패해도 게임은 계속되고 값은 적용됨")
	_st.settings_path = TEST_SETTINGS_PATH
	_remove_settings_file()
	_st.reload()


# --- 3. 일시정지 메뉴 ---

func _test_pause_menu() -> void:
	print("[일시정지 메뉴의 설정]")
	_remove_settings_file()
	_st.reload()
	_open_scene(SCENE5_PATH)
	await _wait_scene(SCENE5_PATH)
	await _until(func(): return _sm.has_checkpoint() and not root.get_node("SoundManager").is_changing_scene())
	await _until(func(): return _player() != null and _player().is_active)
	var player: Control = _player()
	player.typing_speed = 20.0
	await _press_cancel()
	_check(_pm.get_state() == "main" and paused, "ESC 로 메뉴가 열림")
	_check(_pm.settings_button != null and _pm.settings_button.text == "설정", "메뉴에 설정 버튼")
	var order: Array = [_pm.resume_button, _pm.save_button, _pm.load_button, _pm.settings_button, _pm.title_button]
	var ordered := true
	for i in order.size() - 1:
		ordered = ordered and order[i].get_global_rect().position.y < order[i + 1].get_global_rect().position.y
	_check(ordered, "메뉴 순서: 계속하기, 저장하기, 불러오기, 설정, 타이틀로")
	var viewport_height: float = _pm.root_control.get_viewport_rect().size.y
	_check(_pm.title_button.get_global_rect().end.y < viewport_height and _pm.resume_button.get_global_rect().position.y > 0.0, "메뉴 버튼이 모두 화면 안에 있음")

	var panel: Control = _pm.settings_panel
	_click(_pm.settings_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_pm.get_state() == "settings" and panel.visible and not _pm.main_panel.visible and paused, "설정 → 설정 화면, 게임은 계속 멈춰 있음")
	_check(panel.bgm_slider.has_focus(), "첫 포커스는 배경음악 슬라이더")
	_check(panel.bgm_slider.min_value == 0.0 and panel.bgm_slider.max_value == 100.0 and panel.bgm_slider.step == 5.0, "슬라이더는 0~100, 5 단위")
	_check(panel.bgm_name.has_theme_color_override("font_color") and not panel.sfx_name.has_theme_color_override("font_color") and not panel.fullscreen_name.has_theme_color_override("font_color"), "지금 고른 줄(배경음악)의 이름만 분홍으로 보임")

	# 키보드
	await _press_action("ui_right")
	_check(_st.bgm_volume == 100, "100 에서 오른쪽은 그대로")
	await _press_action("ui_left")
	_check(_st.bgm_volume == 95 and panel.bgm_value.text == "95" and absf(_bus_db("BGM") - linear_to_db(0.95)) < DB_TOLERANCE, "왼쪽: 배경음악 95, 숫자와 버스가 바뀜")
	_check(_st.sfx_volume == 100 and _bus_db("SFX") == 0.0, "배경음악을 바꿔도 효과음은 그대로")
	await _press_action("ui_down")
	_check(panel.sfx_slider.has_focus() and panel.sfx_name.has_theme_color_override("font_color") and not panel.bgm_name.has_theme_color_override("font_color"), "아래: 효과음 줄로 포커스와 분홍 이름이 옮겨감")
	await _press_action("ui_left")
	await _press_action("ui_left")
	_check(_st.sfx_volume == 90 and panel.sfx_value.text == "90" and absf(_bus_db("SFX") - linear_to_db(0.9)) < DB_TOLERANCE, "효과음 90")
	_check(panel.preview.playing and panel.preview.bus == "SFX", "효과음을 바꾸면 SFX 버스로 미리 듣기가 나옴")
	await _press_action("ui_down")
	_check(panel.fullscreen_button.has_focus() and panel.fullscreen_button.text == "끔", "아래: 전체 화면 (끔)")
	await _press_action("ui_accept")
	_check(_st.fullscreen and panel.fullscreen_button.text == "켬", "Enter: 전체 화면을 켬")
	await _press_action("ui_accept")
	_check(not _st.fullscreen and panel.fullscreen_button.text == "끔", "Enter 한 번 더: 끔")
	await _press_action("ui_down")
	_check(panel.back_button.has_focus(), "아래: 돌아가기")
	await _press_action("ui_down")
	_check(panel.bgm_slider.has_focus(), "맨 아래에서 아래로 가면 맨 위로 이어짐")
	await _press_action("ui_up")
	_check(panel.back_button.has_focus(), "맨 위에서 위로 가면 맨 아래로 이어짐")
	_check(_pm.settings_button.get_viewport().gui_get_focus_owner() == panel.back_button, "포커스가 설정 화면 밖으로 나가지 않음")

	# 마우스
	await process_frame
	var slider_rect: Rect2 = panel.bgm_slider.get_global_rect()
	_click(Vector2(slider_rect.position.x + slider_rect.size.x * 0.5, slider_rect.get_center().y))
	await process_frame
	await process_frame
	_check(_st.bgm_volume >= 40 and _st.bgm_volume <= 60 and _st.bgm_volume % 5 == 0, "슬라이더 가운데를 클릭하면 50 쯤 (%d)" % _st.bgm_volume)
	_click(panel.fullscreen_button.get_global_rect().get_center())
	await process_frame
	_check(_st.fullscreen, "전체 화면 버튼을 클릭하면 켜짐")
	panel.bgm_slider.value = 0.0
	_check(_st.bgm_volume == 0 and _bus_muted("BGM") and not _bus_muted("SFX"), "슬라이더를 0 으로 내리면 배경음악만 음소거")
	_check(FileAccess.file_exists(TEST_SETTINGS_PATH), "바꾸면 설정 파일에 저장됨")

	# 다시 열면 지금 값이 채워지고 소리는 나지 않는다
	await _press_cancel()
	_check(_pm.get_state() == "main" and paused and _pm.resume_button.has_focus() and not panel.visible, "ESC: 설정에서 메뉴로, 포커스는 계속하기")
	_click(_pm.settings_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(panel.bgm_slider.value == 0.0 and panel.sfx_slider.value == 90.0 and panel.fullscreen_button.text == "켬" and panel.bgm_value.text == "0", "다시 열면 지금 값이 채워져 있음")
	_check(not panel.preview.playing, "열면서 값을 채울 때는 소리를 내지 않음")

	# "돌아가기"
	_click(panel.back_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_pm.get_state() == "main" and paused and _pm.resume_button.has_focus(), "돌아가기: 메뉴로")

	# 닫는 입력이 대사를 넘기지 않는다
	var snapshot_line: Variant = player.current_line
	_click(_pm.settings_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	await _press_cancel()
	_check(_pm.get_state() == "main", "ESC 로 메뉴로 돌아옴")
	_press_enter()
	await process_frame
	await process_frame
	_check(_pm.get_state() == "" and not paused, "Enter 로 계속하기: 메뉴가 닫히고 게임이 다시 진행됨")
	_check(player.current_line == snapshot_line, "설정 화면을 닫는 입력이 대사를 넘기지 않음")
	_st.set_bgm_volume(100)
	_st.set_sfx_volume(100)
	_st.set_fullscreen(false)
	_remove_settings_file()
	await _press_cancel()
	await _press_cancel()
	_check(_pm.get_state() == "" and not paused, "메뉴에서 ESC 로 게임으로")
	SaveSandbox.clear(self)


# --- 4. 타이틀 ---

func _test_title() -> void:
	print("[타이틀의 설정]")
	_open_scene(TITLE_PATH)
	await _wait_scene(TITLE_PATH)
	await _real(0.3)
	var title: Node = current_scene
	var panel: Control = _pm.settings_panel
	_check(title.settings_button != null and title.settings_button.text == "설정", "타이틀에 설정 버튼")
	var buttons: Array = [title.start_button, title.continue_button, title.settings_button, title.credits_button]
	var ordered := true
	var overlap := false
	for i in buttons.size() - 1:
		ordered = ordered and buttons[i].get_global_rect().position.y < buttons[i + 1].get_global_rect().position.y
		overlap = overlap or buttons[i].get_global_rect().intersects(buttons[i + 1].get_global_rect())
	_check(ordered and not overlap, "버튼 순서: 게임 시작, 이어하기, 설정, 제작진 (겹치지 않음)")
	_check(title.settings_button.get_global_rect().end.y < 1080.0 and title.credits_button.get_global_rect().end.y < 1080.0, "버튼이 화면 안에 있음")

	_click(title.settings_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_pm.get_state() == "settings" and panel.visible and not paused and not _pm.main_panel.visible, "설정 → 설정 화면, 게임은 멈추지 않음")
	_check(panel.bgm_slider.has_focus(), "첫 포커스는 배경음악 슬라이더")
	await _press_action("ui_left")
	_check(_st.bgm_volume == 95, "타이틀에서도 값이 바뀜")
	await _press_cancel()
	_check(_pm.get_state() == "" and not panel.visible and current_scene == title and not paused, "ESC: 타이틀로 돌아옴")
	_check(title.settings_button.has_focus(), "닫으면 설정 버튼에 포커스")
	_click(title.settings_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_click(panel.back_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(_pm.get_state() == "" and current_scene == title, "돌아가기: 타이틀로")
	_st.set_bgm_volume(100)

	# 설정 화면이 떠 있는 동안 뒤의 버튼은 동작하지 않는다
	title.settings_button.pressed.emit()
	await process_frame
	await process_frame
	title.credits_button.pressed.emit()
	title.start_button.pressed.emit()
	await _real(0.3)
	_check(current_scene == title and not title.start_button.disabled and not title.credits_button.disabled and _pm.get_state() == "settings", "설정 화면이 떠 있는 동안 뒤의 시작·제작진 버튼이 동작하지 않음")
	await _press_cancel()

	# 게임 시작을 누른 뒤에는 설정이 열리지 않는다
	_click(title.start_button.get_global_rect().get_center())
	await process_frame
	_check(title.start_button.disabled, "게임 시작을 누르면 시작 버튼이 잠김")
	_click(title.settings_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(not _pm.is_open(), "게임 시작 직후 설정을 눌러도 열리지 않음")
	await _wait_scene(SCENE1_PATH)
	await _real(0.3)
	_check(not _pm.is_open() and not paused, "다음 씬에 도착했을 때도 닫혀 있음")
	SaveSandbox.clear(self)


# --- 도구 ---

func _bus_db(bus_name: String) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus_name))


func _bus_muted(bus_name: String) -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(bus_name))


func _write_settings_text(text: String) -> void:
	var file := FileAccess.open(TEST_SETTINGS_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _remove_settings_file() -> void:
	if FileAccess.file_exists(TEST_SETTINGS_PATH):
		DirAccess.remove_absolute(TEST_SETTINGS_PATH)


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


func _wait_scene(path: String) -> void:
	await _until(func(): return current_scene != null and current_scene.scene_file_path == path)


func _open_scene(path: String) -> void:
	change_scene_to_file(path)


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


func _press_action(action: String) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame


func _press_cancel() -> void:
	await _press_action("ui_cancel")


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
	paused = false
	_remove_settings_file()
	await SaveSandbox.cleanup(self)
	print("")
	if _failures == 0:
		print("PASS: %d개 검사 모두 통과" % _checks)
	else:
		printerr("FAIL: %d개 검사 중 %d개 실패" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
