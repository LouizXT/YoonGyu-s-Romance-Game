extends CanvasLayer
## 일시정지 메뉴와 저장 칸 화면·확인 창의 주인 (#79). autoload (scenes/pause_menu.tscn).
##
## 게임 중(SaveManager.has_checkpoint()) ESC 를 누르면 게임을 멈추고(get_tree().paused) 메뉴를 연다.
##   계속하기 / 학생증 / 저장하기 / 불러오기 / 설정 / 타이틀로
## 타이틀의 "이어하기"는 멈추지 않고 저장 칸 화면만, "설정"은 설정 화면만 연다 (open_slots_from_title, open_settings_from_title).
## 확인 창은 confirm() 으로 어디서나 쓴다 (타이틀의 "게임 시작" 등).
##
## 이 노드는 process_mode = ALWAYS 라서 게임이 멈춰 있어도 입력을 받는다.
## 메뉴가 열린 동안 게임 쪽 노드는 일시정지로 입력을 받지 않으므로, 메뉴를 닫는 클릭·Enter 가 뒤의 대사를 넘기지 않는다.

## 메뉴(또는 저장 칸 화면)가 열렸을 때 / 완전히 닫혔을 때 낸다.
signal opened
signal closed

const TITLE_SCENE_PATH: String = "res://scenes/title.tscn"
const STATE_NONE: String = ""
const STATE_MAIN: String = "main"
const STATE_SLOTS: String = "slots"
const STATE_SETTINGS: String = "settings"
const STATE_LOG: String = "log"
const STATE_CARD: String = "card"

@onready var root_control: Control = $Root
@onready var dim: ColorRect = $Root/Dim
@onready var main_panel: Control = $Root/MainPanel
@onready var resume_button: Button = $Root/MainPanel/Margin/VBox/ResumeButton
@onready var card_button: Button = $Root/MainPanel/Margin/VBox/CardButton
@onready var save_button: Button = $Root/MainPanel/Margin/VBox/SaveButton
@onready var load_button: Button = $Root/MainPanel/Margin/VBox/LoadButton
@onready var settings_button: Button = $Root/MainPanel/Margin/VBox/SettingsButton
@onready var title_button: Button = $Root/MainPanel/Margin/VBox/TitleButton
@onready var slots: Control = $Root/SaveSlots
@onready var settings_panel: Control = $Root/SettingsPanel
@onready var dialogue_log: Control = $Root/DialogueLog
@onready var student_card: Control = $Root/StudentCard
@onready var confirm_dialog: Control = $Root/ConfirmDialog

var _state: String = STATE_NONE
## true: 게임 중 ESC 로 연 메뉴(게임이 멈춰 있다). false: 타이틀에서 연 저장 칸 화면.
var _in_game: bool = false
var _busy: bool = false
var _prev_focus: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root_control.visible = false
	main_panel.visible = false
	resume_button.pressed.connect(resume)
	card_button.pressed.connect(_open_card)
	save_button.pressed.connect(_open_slots.bind("save"))
	load_button.pressed.connect(_open_slots.bind("load"))
	settings_button.pressed.connect(_open_settings)
	title_button.pressed.connect(_go_title)
	slots.slot_picked.connect(_on_slot_picked)
	slots.back_requested.connect(_on_slots_back)
	settings_panel.back_requested.connect(_on_settings_back)
	dialogue_log.back_requested.connect(resume)
	student_card.back_requested.connect(_show_main)
	MenuFocus.ring([resume_button, card_button, save_button, load_button, settings_button, title_button])


func is_open() -> bool:
	return _state != STATE_NONE


## 메뉴 상태 ("", "main", "slots", "settings", "log", "card"). 테스트에서 읽는다.
func get_state() -> String:
	return _state


func _input(event: InputEvent) -> void:
	# 기록 화면(#115)은 L 로도 닫는다. 대사 재생기의 L(열기)이 먼저 처리되면 이 입력은 오지 않는다
	if _state == STATE_LOG and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_L:
		get_viewport().set_input_as_handled()
		resume()
		return
	if not event.is_action_pressed("ui_cancel"):
		return
	if _state == STATE_NONE:
		# 타이틀의 새 게임 확인 창만 떠 있을 때: ESC 는 취소
		if confirm_dialog.is_asking():
			get_viewport().set_input_as_handled()
			confirm_dialog.answer(false)
			return
		# 타이틀·제작진처럼 체크포인트가 없는 화면, 씬 전환 중에는 열지 않는다
		if SaveManager.has_checkpoint() and not get_tree().paused:
			get_viewport().set_input_as_handled()
			open_menu()
		return
	get_viewport().set_input_as_handled()
	if confirm_dialog.is_asking():
		confirm_dialog.answer(false)
	elif _state == STATE_SLOTS:
		_on_slots_back()
	elif _state == STATE_SETTINGS:
		_on_settings_back()
	elif _state == STATE_CARD:
		_show_main()
	elif _state == STATE_MAIN or _state == STATE_LOG:
		resume()


# --- 열기·닫기 ---

## 게임을 멈추고 일시정지 메뉴를 연다.
func open_menu() -> void:
	# 씬 전환 페이드 중에는 열지 않는다. 페이드 레이어(128)가 메뉴(100)보다 위라 검은 화면 아래에서 게임만 멈춘다
	if is_open() or not SaveManager.has_checkpoint() or SoundManager.is_changing_scene():
		return
	_in_game = true
	_prev_focus = root_control.get_viewport().gui_get_focus_owner()
	get_tree().paused = true
	root_control.visible = true
	_show_main()
	opened.emit()


## 대화 기록 화면을 연다 (#115). open_menu() 와 같은 조건에서 열고 게임을 멈춘다.
## 닫을 때(ESC·L·"닫기")는 메뉴를 거치지 않고 바로 게임으로 돌아간다. 열 때 스킵은 끈다.
func open_log() -> void:
	if is_open() or not SaveManager.has_checkpoint() or SoundManager.is_changing_scene():
		return
	DialogueControl.stop_skip()
	_in_game = true
	_prev_focus = root_control.get_viewport().gui_get_focus_owner()
	get_tree().paused = true
	root_control.visible = true
	main_panel.visible = false
	_state = STATE_LOG
	dialogue_log.open(DialogueControl.log)
	opened.emit()


func _show_main() -> void:
	_state = STATE_MAIN
	slots.close()
	settings_panel.close()
	dialogue_log.close()
	student_card.close()
	main_panel.visible = true
	resume_button.grab_focus()


## 메뉴를 닫고 게임을 다시 진행한다.
func resume() -> void:
	if _state == STATE_NONE:
		return
	_close_all()
	get_tree().paused = false
	if is_instance_valid(_prev_focus) and _prev_focus.is_visible_in_tree() and _prev_focus.focus_mode != Control.FOCUS_NONE:
		_prev_focus.grab_focus()
	_prev_focus = null


func _close_all() -> void:
	_state = STATE_NONE
	root_control.visible = false
	main_panel.visible = false
	slots.close()
	settings_panel.close()
	dialogue_log.close()
	student_card.close()
	closed.emit()


## 타이틀의 "이어하기": 게임을 멈추지 않고 불러오기 저장 칸 화면만 연다. 닫힐 때까지 기다린다.
func open_slots_from_title() -> void:
	if is_open():
		return
	_in_game = false
	_state = STATE_SLOTS
	root_control.visible = true
	main_panel.visible = false
	slots.open("load")
	opened.emit()
	await closed


## 타이틀의 "설정": 게임을 멈추지 않고 설정 화면만 연다. 닫힐 때까지 기다린다.
func open_settings_from_title() -> void:
	if is_open():
		return
	_in_game = false
	_state = STATE_SETTINGS
	root_control.visible = true
	main_panel.visible = false
	settings_panel.open()
	opened.emit()
	await closed


func _open_card() -> void:
	_state = STATE_CARD
	main_panel.visible = false
	student_card.open()


func _open_settings() -> void:
	_state = STATE_SETTINGS
	main_panel.visible = false
	settings_panel.open()


func _on_settings_back() -> void:
	if _in_game:
		_show_main()
	else:
		_close_all()


func _open_slots(mode: String) -> void:
	_state = STATE_SLOTS
	main_panel.visible = false
	slots.open(mode)


func _on_slots_back() -> void:
	if _in_game:
		_show_main()
	else:
		_close_all()


## 확인 창을 띄우고 답을 기다린다. true = 확인.
## 메뉴가 닫혀 있을 때(타이틀)는 확인 창만 띄운다. 확인 창은 Root 의 자식이라 Root 를 잠깐 켠다.
func confirm(message: String, yes_text: String = "확인", no_text: String = "취소") -> bool:
	var standalone := not root_control.visible
	if standalone:
		root_control.visible = true
		dim.visible = false # 확인 창이 자기 어둠막을 가지고 있다
	var yes: bool = await confirm_dialog.ask(message, yes_text, no_text)
	if standalone:
		root_control.visible = false
		dim.visible = true
	return yes


# --- 칸 고르기 ---

func _on_slot_picked(slot_id: String) -> void:
	if _busy:
		return
	_busy = true
	if slots.mode == "save":
		await _save_slot(slot_id)
	else:
		await _load_slot(slot_id)
	_busy = false


func _save_slot(slot_id: String) -> void:
	# 이미 쓴 칸(깨진 칸 포함)에는 확인을 받고 덮어쓴다
	if SaveManager.slot_has_file(slot_id):
		var slot_label: String = slots.slot_name(slot_id)
		if not await confirm("%s 칸에 이미 저장이 있습니다.\n%s\n덮어쓸까요?" % [slot_label, _overwrite_message(slot_id)], "덮어쓰기", "취소"):
			return
	var ok := SaveManager.save_to_slot(slot_id)
	slots.refresh()
	if ok:
		slots.show_message("저장했습니다")
	else:
		slots.show_message("저장하지 못했습니다. 저장 칸은 그대로입니다.", true)
	if slots.row_buttons.has(slot_id) and not slots.row_buttons[slot_id].disabled:
		slots.row_buttons[slot_id].grab_focus()


## 덮어쓰기 확인 창의 둘째 줄: 그 칸의 기존 저장 내용. 호감도는 지금 값이 아니라 저장된 값이다.
func _overwrite_message(slot_id: String) -> String:
	var info: Dictionary = SaveManager.get_slot_info(slot_id)
	match info["status"]:
		SaveManager.STATUS_BROKEN:
			return "불러올 수 없음 · 파일이 손상되었습니다"
		SaveManager.STATUS_NEWER:
			return "불러올 수 없음 · 더 새로운 버전의 저장 파일입니다"
	var text := "%s · 은별 호감도 %d" % [String(info["label"]), int(info["affection"])]
	var saved_at: String = String(info["saved_at"])
	if saved_at != "":
		text += " · " + saved_at
	return text


func _load_slot(slot_id: String) -> void:
	# 게임 도중이면 저장하지 않은 진행이 사라진다는 확인을 받는다
	if _in_game and not await confirm("저장하지 않은 진행은 사라집니다.\n불러올까요?", "불러오기", "취소"):
		return
	if SaveManager.load_from_slot(slot_id):
		# 일시정지는 load_from_slot 이 이미 풀었다
		_prev_focus = null
		_close_all()
		return
	slots.refresh()
	slots.show_message("불러올 수 없는 저장입니다", true)


func _go_title() -> void:
	if _busy:
		return
	_busy = true
	if await confirm("저장하지 않은 진행은 사라집니다.\n타이틀로 갈까요?", "타이틀로", "취소"):
		_prev_focus = null
		_close_all()
		get_tree().paused = false
		SaveManager.clear_checkpoint()
		# Scene 4 선택지가 줄인 볼륨 등을 되돌려, 타이틀 음악이 안 들리는 일이 없게 한다
		SoundManager.reset_audio(SoundManager.get_music_path())
		SoundManager.next_start_title = ""
		SoundManager.change_scene_instant(TITLE_SCENE_PATH)
	_busy = false
