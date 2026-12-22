extends Control
## 평일 루프 최소판 (#53).
## 월~금 하루를 등교 → 수업 → 점심 → 방과후 → 하교 시간대로 나눠 진행한다.
## 시간대마다 data/weekday_schedule.json 에 적힌 대로
##   - event: 메뉴 없이 그 장면을 바로 재생하고
##   - actions: 행동 메뉴(텍스트 버튼)를 띄워 고른 장면을 재생한다.
## 장면은 이 씬 안의 대사 재생기(dialogue_player.gd, embedded 모드)가 재생하고,
## 호감도는 대본 안의 do GameState.add_affection(...) 이 바꾼다.
##
## 날짜와 시간대는 GameState(day, time_slot)에 있다. 이 씬은 GameState 의 지금 시간부터 시작한다.
##
## 주말 단계로 넘기는 지점 (#54):
##   금요일 하교 장면이 끝나면 week_finished 시그널을 낸 뒤 next_scene_path 로 씬을 바꾼다.
##   기본값은 WEEKEND_SCENE_PATH(주말 단계 씬 scenes/weekend.tscn, #54)다.
##   이때 GameState 는 금요일(day 4) 하교(time_slot 4)에 멈춰 있다. 주말 시간 진행은 주말 단계가 맡는다.

## 시간대가 시작될 때 낸다. kind 는 "event" 또는 "actions" (일정이 비어 있으면 "none").
signal slot_started(day: int, time_slot: int, kind: String)
## 행동 메뉴를 띄웠을 때 낸다. labels 는 버튼 문구 목록.
signal menu_shown(labels: Array)
## 행동을 골랐을 때 낸다.
signal action_chosen(index: int)
## 금요일 하교까지 끝났을 때, 씬을 바꾸기 직전에 낸다. 주말 단계(#54)가 이어받는 지점.
signal week_finished

## 주말 단계 씬 (#54).
const WEEKEND_SCENE_PATH: String = "res://scenes/weekend.tscn"
const SCHEDULE_PATH: String = "res://data/weekday_schedule.json"
## 평일 마지막 요일 (GameState.WEEKDAY_IDS 번호). 4 = 금요일.
const LAST_WEEKDAY: int = 4

@export_file("*.tscn") var next_scene_path: String = WEEKEND_SCENE_PATH
## 시간대 사이에 쉬는 시간
@export var slot_pause: float = 0.4
@export var fade_duration: float = 0.6

@onready var dialogue_player: Control = $DialoguePlayer
## 행동 메뉴 (scripts/action_menu.gd, #54 에서 주말 단계와 함께 쓰도록 분리)
@onready var action_menu: Control = $ActionMenu
@onready var day_label: Label = $Hud/Margin/VBox/DayLabel
@onready var d_day_label: Label = $Hud/Margin/VBox/DDayLabel
@onready var black_screen: ColorRect = $BlackScreen

var schedule: Dictionary = {}
## 지금 메뉴에 떠 있는 버튼들 (테스트에서도 읽는다)
var action_buttons: Array[Button]:
	get:
		return action_menu.buttons


func _ready() -> void:
	action_menu.shown.connect(func(labels: Array): menu_shown.emit(labels))
	action_menu.chosen.connect(func(index: int): action_chosen.emit(index))
	schedule = load_schedule(SCHEDULE_PATH)
	_run_week()


## 일정 JSON 을 읽는다. 읽지 못하면 빈 Dictionary.
static func load_schedule(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		push_error("weekday_loop: 일정 파일을 읽지 못했습니다: %s" % path)
		return {}
	var data = JSON.parse_string(text)
	if not data is Dictionary:
		push_error("weekday_loop: 일정 파일 형식이 잘못됐습니다: %s" % path)
		return {}
	return data


## 요일·시간대의 일정. {"event": {...}} 또는 {"actions": [...]} 꼴로 돌려준다. 없으면 빈 Dictionary.
func get_slot_entry(weekday_id: String, time_slot_id: String) -> Dictionary:
	var day_entry: Dictionary = schedule.get("days", {}).get(weekday_id, {})
	var entry: Dictionary = day_entry.get(time_slot_id, {})
	if entry.has("actions") and entry["actions"] is String:
		# action_sets 의 이름으로 적은 목록을 펼친다
		var set_name: String = entry["actions"]
		var action_sets: Dictionary = schedule.get("action_sets", {})
		if not action_sets.has(set_name):
			push_error("weekday_loop: action_sets 에 없는 이름입니다: %s" % set_name)
			return {}
		return {"actions": action_sets[set_name]}
	return entry


func _run_week() -> void:
	_update_hud()
	if GameState.get_weekday() > LAST_WEEKDAY:
		push_warning("weekday_loop: 주말(%s)에 평일 루프가 열렸습니다. 바로 주말 단계로 넘깁니다." % GameState.get_weekday_name())
		_finish_week()
		return

	# 월요일 등교부터 시작하면 이번 주 시작 호감도를 기록한다 (일요일 밤 정리에서 씀, #54)
	if GameState.get_weekday() == 0 and GameState.time_slot == 0:
		GameState.start_week()

	black_screen.visible = true
	black_screen.color.a = 1.0
	var fade_in := create_tween()
	fade_in.tween_property(black_screen, "color:a", 0.0, fade_duration)
	await fade_in.finished
	black_screen.visible = false

	while true:
		_update_hud()
		await _run_slot()
		if GameState.get_weekday() == LAST_WEEKDAY and GameState.is_last_time_slot():
			break
		GameState.advance_time_slot()
		await get_tree().create_timer(slot_pause, false).timeout
	_finish_week()


## 지금 시간대 하나를 진행한다.
func _run_slot() -> void:
	# 세이브·로드 (#79): 메뉴나 장면을 띄우기 전 시점을 체크포인트로 남긴다. 자동 저장은 하루의 첫 시간대만.
	SaveManager.mark_checkpoint(scene_file_path, "%s요일 %s" % [GameState.get_weekday_name(), GameState.get_time_slot_name()], {}, "", GameState.time_slot == 0)
	var entry := get_slot_entry(GameState.get_weekday_id(), GameState.get_time_slot_id())
	if entry.has("event"):
		slot_started.emit(GameState.day, GameState.time_slot, "event")
		await _play_scene(entry["event"])
	elif entry.has("actions") and entry["actions"].size() > 0:
		slot_started.emit(GameState.day, GameState.time_slot, "actions")
		var index: int = await _choose_action(entry["actions"])
		await _play_scene(entry["actions"][index])
	else:
		slot_started.emit(GameState.day, GameState.time_slot, "none")
		push_warning("weekday_loop: 일정이 비어 있어 넘어갑니다: %s %s" % [GameState.get_weekday_id(), GameState.get_time_slot_id()])


## 장면 하나({"dialogue": 경로, "title": 제목})를 재생하고 끝날 때까지 기다린다.
func _play_scene(scene_entry: Dictionary) -> void:
	var resource: DialogueResource = load(scene_entry.get("dialogue", ""))
	if resource == null:
		push_error("weekday_loop: 대본을 불러오지 못했습니다: %s" % scene_entry)
		return
	if dialogue_player.play(resource, scene_entry.get("title", "start")):
		await dialogue_player.finished


## 행동 메뉴를 띄우고 고른 번호를 돌려준다.
## 입력: 마우스 클릭, 또는 키보드 Enter(위아래 화살표로 버튼 이동). 대화창과 같다.
func _choose_action(actions: Array) -> int:
	var labels: Array = actions.map(func(a): return a.get("label", "?"))
	var prompt := "%s요일 %s, 무엇을 할까?" % [GameState.get_weekday_name(), GameState.get_time_slot_name()]
	return await action_menu.choose(labels, prompt)


## 화면 구석 표시: 요일·시간대·D-day
func _update_hud() -> void:
	day_label.text = "%s요일 · %s" % [GameState.get_weekday_name(), GameState.get_time_slot_name()]
	var d_day: Dictionary = schedule.get("d_day", {})
	if d_day.has("day"):
		var left: int = int(d_day["day"]) - GameState.day
		var count := ("D-%d" % left) if left > 0 else ("D-DAY" if left == 0 else "D+%d" % -left)
		d_day_label.text = "%s %s" % [d_day.get("label", ""), count]
		d_day_label.visible = true
	else:
		d_day_label.visible = false


func _finish_week() -> void:
	week_finished.emit()
	black_screen.visible = true
	var fade_out := create_tween()
	fade_out.tween_property(black_screen, "color:a", 1.0, fade_duration)
	await fade_out.finished
	if next_scene_path == "":
		push_warning("weekday_loop: next_scene_path 가 비어 있습니다")
		return
	get_tree().change_scene_to_file(next_scene_path)
