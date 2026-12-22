extends Control
## 주말 최소판 (#54).
## 평일 루프(weekday_loop.gd)가 금요일 하교 뒤 이 씬으로 넘어온다. 한 씬 안에서 아래 순서로 진행한다.
##   1. 금요일 밤 DM: 휴대폰 DM 창(phone_dm.tscn)에서 은별에게 주말 약속을 건다.
##      성사 여부는 GameState.get_appointment_result() 가 정하고, 성사되면 DM 대본이 GameState.set_appointment() 를 부른다.
##   2. 주말 4칸: 토 오전 / 토 오후 / 일 오전 / 일 오후. 칸마다 행동 메뉴(action_menu.gd)에서 하나를 고른다.
##      데이트는 아직 하지 않은 약속이 있을 때만 메뉴 맨 앞에 나온다. 나머지는 data/weekend_schedule.json 의 actions.
##      장면은 이 씬 안의 대사 재생기(dialogue_player.gd, embedded 모드)가 재생한다.
##   3. 일요일 밤 정리: 이번 주 호감도 변화(월요일 등교 때 → 지금)와 주말 결과를 보여 준다.
##   4. "다음" 을 누르면 weekend_finished 시그널을 낸 뒤 next_scene_path 로 씬을 바꾼다.
##
## 다음 단계(엔딩 판정, #55)로 넘기는 지점:
##   기본값은 NEXT_STAGE_SCENE_PATH(엔딩 판정 씬 scenes/ending.tscn)다.
##   이때 GameState 는 일요일 밤(day 6, time_slot 2)에 멈춰 있다. 다음 주 월요일은 GameState.set_time(day + 1, 0).

## 단계가 시작될 때 낸다. phase 는 "friday_dm", "weekend_slots", "sunday_night".
signal phase_started(phase: String)
## 주말 칸이 시작될 때 낸다.
signal slot_started(day: int, time_slot: int)
## 주말 칸 메뉴를 띄웠을 때 낸다. labels 는 버튼 문구 목록.
signal menu_shown(labels: Array)
## 메뉴에서 골랐을 때 낸다.
signal action_chosen(index: int)
## 일요일 밤 정리 화면을 띄웠을 때 낸다. text 는 화면에 보이는 정리 문구.
signal summary_shown(text: String)
## 일요일 밤 정리까지 끝났을 때, 씬을 바꾸기 직전에 낸다. 엔딩 판정(#55, scenes/ending.tscn)이 이어받는 지점.
signal weekend_finished

## 다음 단계 씬: 엔딩 판정 (#55)
const NEXT_STAGE_SCENE_PATH: String = "res://scenes/ending.tscn"
const SCHEDULE_PATH: String = "res://data/weekend_schedule.json"
## 주말 칸: [이번 주 월요일부터 센 날짜, 주말 시간대 번호(GameState.WEEKEND_SLOT_IDS)]
const WEEKEND_SLOTS: Array = [[5, 0], [5, 1], [6, 0], [6, 1]]
## 일요일 밤 정리 시간: 일요일(6) 밤(2)
const SUNDAY_NIGHT: Array = [6, 2]
## 일요일 밤 정리에 호감도 변화를 보여 줄 캐릭터
const SUMMARY_CHARACTERS: Dictionary = {"eunbyeol": "은별"}

@export_file("*.tscn") var next_scene_path: String = NEXT_STAGE_SCENE_PATH
## 칸 사이에 쉬는 시간
@export var slot_pause: float = 0.4
@export var fade_duration: float = 0.6

@onready var dialogue_player: Control = $DialoguePlayer
@onready var action_menu: Control = $ActionMenu
@onready var phone_dm: Control = $PhoneDM
@onready var day_label: Label = $Hud/Margin/VBox/DayLabel
@onready var summary_panel: Control = $Summary
@onready var summary_label: Label = $Summary/Panel/Margin/VBox/Text
@onready var summary_button: Button = $Summary/Panel/Margin/VBox/NextButton
@onready var black_screen: ColorRect = $BlackScreen

var schedule: Dictionary = {}
## 데이트 대본이 set date_score += 1 로 쓰는 점수. 데이트를 시작할 때마다 0 으로 맞춘다.
var date_score: int = 0
## 이번 주말에 한 일: [칸 이름, 메뉴 문구] 목록 (정리 화면과 테스트에서 읽는다)
var activity_log: Array = []
## 지금 메뉴에 떠 있는 버튼들 (테스트에서도 읽는다)
var action_buttons: Array[Button]:
	get:
		return action_menu.buttons
## 이번 주 월요일의 GameState.day
var _week_base: int = 0
## 불러오기로 들어왔을 때 이어 할 지점 (#79): {"phase": "friday_dm" / "slots" / "sunday_night", "slot": 칸 번호}. 처음부터면 빈 Dictionary.
var _resume: Dictionary = {}


func _ready() -> void:
	summary_panel.visible = false
	action_menu.shown.connect(func(labels: Array): menu_shown.emit(labels))
	action_menu.chosen.connect(func(index: int): action_chosen.emit(index))
	# 데이트 대본의 set date_score … 가 이 노드를 읽고 쓴다
	dialogue_player.extra_game_states = [self]
	schedule = load_schedule(SCHEDULE_PATH)
	_week_base = GameState.day - GameState.get_weekday()
	_resume = _parse_progress(SaveManager.take_progress(scene_file_path))
	_run_weekend()


## 주말 데이터 JSON 을 읽는다. 읽지 못하면 빈 Dictionary.
static func load_schedule(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		push_error("weekend: 주말 데이터 파일을 읽지 못했습니다: %s" % path)
		return {}
	var data = JSON.parse_string(text)
	if not data is Dictionary:
		push_error("weekend: 주말 데이터 파일 형식이 잘못됐습니다: %s" % path)
		return {}
	return data


## 지금 주말 칸 메뉴에 나올 항목들 ({"label", "dialogue", "title"}, 데이트면 "date": 상대 id).
## 아직 하지 않은 약속이 있으면 데이트가 맨 앞에 온다.
func get_slot_options() -> Array:
	var options: Array = []
	if GameState.has_pending_date():
		var date_entry: Dictionary = schedule.get("dates", {}).get(GameState.appointment, {})
		if date_entry.is_empty():
			push_warning("weekend: 데이트 장면이 없는 약속 상대입니다: %s" % GameState.appointment)
		else:
			var option := date_entry.duplicate()
			option["date"] = GameState.appointment
			options.append(option)
	options.append_array(schedule.get("actions", []))
	return options


## 저장 파일의 진행 정보를 이어 할 지점으로 바꾼다. 알 수 없는 값이면 빈 Dictionary(처음부터). activity_log 도 여기서 복원한다. (#79)
func _parse_progress(progress: Dictionary) -> Dictionary:
	var phase: String = String(progress.get("phase", ""))
	if not ["friday_dm", "slots", "sunday_night"].has(phase):
		return {}
	var slot: int = clampi(int(progress.get("slot", 0)), 0, WEEKEND_SLOTS.size() - 1)
	activity_log = []
	for entry in progress.get("activity_log", []):
		if entry is Array and entry.size() == 2:
			activity_log.append([String(entry[0]), String(entry[1])])
	return {"phase": phase, "slot": slot}


## 지금 시점을 체크포인트로 남긴다 (#79). progress 에 주말에 한 일(activity_log)을 함께 넣는다.
func _mark_checkpoint(phase: String, slot: int, label: String, auto_save: bool) -> void:
	var progress := {"phase": phase, "slot": slot, "activity_log": activity_log.duplicate(true)}
	SaveManager.mark_checkpoint(scene_file_path, label, progress, "", auto_save)


func _run_weekend() -> void:
	var phase: String = _resume.get("phase", "friday_dm")
	black_screen.visible = true
	black_screen.color.a = 1.0
	if phase == "friday_dm":
		_set_hud("금요일 · 밤")
	else:
		_update_hud()
	var fade_in := create_tween()
	fade_in.tween_property(black_screen, "color:a", 0.0, fade_duration)
	await fade_in.finished
	black_screen.visible = false

	# 1. 금요일 밤 DM (불러온 경우 이미 지난 단계는 건너뛴다)
	if phase == "friday_dm":
		_mark_checkpoint("friday_dm", 0, "금요일 밤 DM", true)
		phase_started.emit("friday_dm")
		var dm: Dictionary = schedule.get("dm", {})
		var dm_resource: DialogueResource = load(dm.get("dialogue", ""))
		if dm_resource and phone_dm.open(dm_resource, dm.get("title", "start"), dm.get("contact", "")):
			await phone_dm.finished
		else:
			push_error("weekend: 금요일 밤 DM 대본을 열지 못했습니다: %s" % dm)

	# 2. 주말 4칸
	if phase != "sunday_night":
		phase_started.emit("weekend_slots")
		var first_slot: int = _resume.get("slot", 0) if phase == "slots" else 0
		for i in range(first_slot, WEEKEND_SLOTS.size()):
			var slot: Array = WEEKEND_SLOTS[i]
			await get_tree().create_timer(slot_pause, false).timeout
			GameState.set_time(_week_base + slot[0], slot[1])
			_update_hud()
			# 체크포인트: 시간을 맞춘 뒤, 메뉴를 띄우기 전. 자동 저장은 토·일 오전만
			_mark_checkpoint("slots", i, "%s요일 %s" % [GameState.get_weekday_name(), GameState.get_time_slot_name()], slot[1] == 0)
			slot_started.emit(GameState.day, GameState.time_slot)
			await _run_slot()

	# 3. 일요일 밤 정리
	if phase != "sunday_night":
		await get_tree().create_timer(slot_pause, false).timeout
	GameState.set_time(_week_base + SUNDAY_NIGHT[0], SUNDAY_NIGHT[1])
	_update_hud()
	_mark_checkpoint("sunday_night", 0, "일요일 밤 정리", true)
	phase_started.emit("sunday_night")
	await _show_summary()
	_finish_weekend()


## 주말 칸 하나: 메뉴에서 고르고 그 장면을 재생한다.
func _run_slot() -> void:
	var options := get_slot_options()
	var labels: Array = options.map(func(o): return o.get("label", "?"))
	var prompt := "%s요일 %s, 무엇을 할까?" % [GameState.get_weekday_name(), GameState.get_time_slot_name()]
	var index: int = await action_menu.choose(labels, prompt)
	var option: Dictionary = options[index]
	activity_log.append(["%s %s" % [GameState.get_weekday_name(), GameState.get_time_slot_name()], option.get("label", "?")])
	if option.has("date"):
		# 고르는 순간 약속을 쓴 것으로 본다. 같은 주말에 데이트는 한 번만 나온다.
		GameState.mark_appointment_done()
		date_score = 0
	await _play_scene(option)


## 장면 하나({"dialogue": 경로, "title": 제목})를 재생하고 끝날 때까지 기다린다.
func _play_scene(scene_entry: Dictionary) -> void:
	var resource: DialogueResource = load(scene_entry.get("dialogue", ""))
	if resource == null:
		push_error("weekend: 대본을 불러오지 못했습니다: %s" % scene_entry)
		return
	if dialogue_player.play(resource, scene_entry.get("title", "start")):
		await dialogue_player.finished


## 일요일 밤 정리 문구. 이번 주 호감도 변화(월요일 등교 → 지금)와 주말 결과.
func build_summary_text() -> String:
	var lines: Array[String] = []
	for id in SUMMARY_CHARACTERS:
		var start: int = GameState.get_week_start_affection(id)
		var now: int = GameState.get_affection(id)
		lines.append("%s 호감도  %d → %d  (%+d)" % [SUMMARY_CHARACTERS[id], start, now, now - start])
	lines.append("")
	if GameState.has_appointment():
		var partner: String = SUMMARY_CHARACTERS.get(GameState.appointment, GameState.appointment)
		var result := "약속만 하고 만나지 않음"
		if GameState.appointment_done:
			match GameState.get_flag("date_result_%s" % GameState.appointment, ""):
				"success": result = "성공"
				"fail": result = "어색하게 끝남"
				_: result = "함"
		lines.append("주말 데이트: %s — %s" % [partner, result])
	else:
		lines.append("주말 데이트: 약속 없음")
	for entry in activity_log:
		lines.append("  %s  %s" % [entry[0], entry[1]])
	return "\n".join(lines)


func _show_summary() -> void:
	summary_label.text = build_summary_text()
	summary_panel.visible = true
	summary_panel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(summary_panel, "modulate:a", 1.0, fade_duration)
	summary_button.grab_focus()
	summary_shown.emit(summary_label.text)
	await summary_button.pressed
	summary_button.disabled = true


func _set_hud(text: String) -> void:
	day_label.text = text


## 화면 구석 표시: 요일·시간대
func _update_hud() -> void:
	_set_hud("%s요일 · %s" % [GameState.get_weekday_name(), GameState.get_time_slot_name()])


func _finish_weekend() -> void:
	weekend_finished.emit()
	black_screen.visible = true
	var fade_out := create_tween()
	fade_out.tween_property(black_screen, "color:a", 1.0, fade_duration)
	await fade_out.finished
	if next_scene_path == "":
		push_warning("weekend: next_scene_path 가 비어 있습니다")
		return
	get_tree().change_scene_to_file(next_scene_path)
