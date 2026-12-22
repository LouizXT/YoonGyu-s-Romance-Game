extends Control
## 엔딩 판정 최소판 (#55).
## 주말 단계(weekend.gd)가 일요일 밤 정리 뒤 이 씬으로 넘어온다. 한 씬 안에서 아래 순서로 진행한다.
##   1. 결정적 순간: 은별 루트 대본(dialogue/ending/moment_eunbyeol.dialogue)을 재생한다.
##      단서 플래그가 있으면 열리는 선택지가 있고, 없으면 회색으로 잠겨 보인다.
##   2. 판정: judge() 가 호감도·단서·선택으로 happy / normal / bad 를 정한다.
##   3. 엔딩 장면: dialogue/ending/endings_eunbyeol.dialogue 의 해당 제목을 재생한다.
##   4. 엔딩 카드: 엔딩 이름, 최종 호감도, 배드면 "어디서 갈렸는지" 힌트 한 줄. "타이틀로" 버튼.
##   5. 버튼을 누르면 GameState.start_new_game() 으로 새 게임 상태를 만들고 타이틀로 간다.
##
## 판정 규칙(기준 호감도·단서·대본·문구)은 data/ending_rules.json 에 있고, 판정 자체는 decide() 한 곳에서만 한다.
## 수치와 문구는 모두 임시값이다. 자세한 내용은 docs/ENDING.md.

## 단계가 시작될 때 낸다. phase 는 "moment", "ending_scene", "card".
signal phase_started(phase: String)
## 판정이 끝났을 때 낸다. kind 는 "happy" / "normal" / "bad".
signal ending_decided(kind: String)
## 엔딩 카드를 띄웠을 때 낸다. kind 는 엔딩 종류, text 는 카드에 보이는 문구.
signal card_shown(kind: String, text: String)
## "타이틀로" 를 눌러 새 게임 상태를 만든 직후, 씬을 바꾸기 직전에 낸다.
signal ending_finished

const HAPPY: String = "happy"
const NORMAL: String = "normal"
const BAD: String = "bad"

const RULES_PATH: String = "res://data/ending_rules.json"
const TITLE_SCENE_PATH: String = "res://scenes/title.tscn"
## 지금 엔딩을 판정하는 캐릭터 (첫 플레이 가능 빌드는 은별 한 명)
const CHARACTER_ID: String = "eunbyeol"
## 카드에 호감도를 보여 줄 때 쓰는 이름
const CHARACTER_NAME: String = "은별"

@export_file("*.tscn") var title_scene_path: String = TITLE_SCENE_PATH
@export var fade_duration: float = 0.6

@onready var dialogue_player: Control = $DialoguePlayer
@onready var card_panel: Control = $Card
@onready var card_title: Label = $Card/Panel/Margin/VBox/Title
@onready var card_text: Label = $Card/Panel/Margin/VBox/Text
@onready var title_button: Button = $Card/Panel/Margin/VBox/TitleButton
@onready var black_screen: ColorRect = $BlackScreen

var rules: Dictionary = {}
## 판정 결과 ("happy" / "normal" / "bad"). 판정 전에는 "".
var result: String = ""


func _ready() -> void:
	card_panel.visible = false
	rules = load_rules(RULES_PATH)
	# 세이브·로드 (#79): 결정적 순간 전을 체크포인트로 남기고 자동 저장한다
	SaveManager.mark_checkpoint(scene_file_path, "엔딩 — 결정적 순간", {}, "", true)
	_run_ending()


## 판정 규칙 JSON 을 읽는다. 읽지 못하면 빈 Dictionary.
static func load_rules(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		push_error("ending: 판정 규칙 파일을 읽지 못했습니다: %s" % path)
		return {}
	var data = JSON.parse_string(text)
	if not data is Dictionary:
		push_error("ending: 판정 규칙 파일 형식이 잘못됐습니다: %s" % path)
		return {}
	return data


func get_rule() -> Dictionary:
	return rules.get(CHARACTER_ID, {})


## 판정 규칙 한 곳. 값만 받아 happy / normal / bad 를 돌려준다.
##   호감도가 min_affection 미만: bad
##   기준 이상 + 단서를 모두 가짐 + 결정적 순간에서 열린 선택지를 고름: happy
##   그 밖(기준 이상이지만 단서나 선택이 모자람): normal
static func decide(affection: int, min_affection: int, has_all_clues: bool, chose_open_choice: bool) -> String:
	if affection < min_affection:
		return BAD
	if has_all_clues and chose_open_choice:
		return HAPPY
	return NORMAL


## 지금 GameState 로 엔딩을 판정한다.
func judge() -> String:
	var rule := get_rule()
	var has_all_clues: bool = true
	for clue in rule.get("clues", []):
		if not GameState.has_flag(String(clue)):
			has_all_clues = false
	var opened: bool = GameState.get_flag(String(rule.get("choice_flag", "")), false) == true
	return decide(GameState.get_affection(CHARACTER_ID), int(rule.get("min_affection", 0)), has_all_clues, opened)


## 배드 엔딩에서 보여 줄 "어디서 갈렸는지" 힌트 한 줄. 위에서부터 처음 맞는 것:
## 약속 없음 → 약속만 하고 데이트 안 함 → 데이트 실패 → 그 밖(호감도 부족)
func get_bad_hint() -> String:
	var hints: Dictionary = get_rule().get("bad_hints", {})
	var key := "low_affection"
	if not GameState.has_appointment(CHARACTER_ID):
		key = "no_appointment"
	elif not GameState.appointment_done:
		key = "appointment_skipped"
	elif GameState.get_flag("date_result_%s" % CHARACTER_ID, "") == "fail":
		key = "date_failed"
	return String(hints.get(key, ""))


## 엔딩 카드에 보일 문구: 최종 호감도, 배드면 힌트 한 줄.
func build_card_text(kind: String) -> String:
	var lines: Array[String] = ["%s 호감도  %d" % [CHARACTER_NAME, GameState.get_affection(CHARACTER_ID)]]
	if kind == BAD:
		lines.append("")
		lines.append(get_bad_hint())
	return "\n".join(lines)


func _run_ending() -> void:
	black_screen.visible = true
	black_screen.color.a = 1.0
	var fade_in := create_tween()
	fade_in.tween_property(black_screen, "color:a", 0.0, fade_duration)
	await fade_in.finished
	black_screen.visible = false

	# 1. 결정적 순간
	phase_started.emit("moment")
	await _play_scene(get_rule().get("moment", {}))

	# 2. 판정
	result = judge()
	ending_decided.emit(result)

	# 3. 엔딩 장면
	phase_started.emit("ending_scene")
	var ending_entry: Dictionary = get_rule().get("endings", {}).get(result, {})
	await _play_scene(ending_entry)

	# 4. 엔딩 카드
	phase_started.emit("card")
	await _show_card(ending_entry)

	# 5. 새 게임 상태로 타이틀 복귀
	_finish_ending()


## 장면 하나({"dialogue": 경로, "title": 제목})를 재생하고 끝날 때까지 기다린다.
func _play_scene(scene_entry: Dictionary) -> void:
	var resource: DialogueResource = load(scene_entry.get("dialogue", ""))
	if resource == null:
		push_error("ending: 대본을 불러오지 못했습니다: %s" % scene_entry)
		return
	if dialogue_player.play(resource, scene_entry.get("title", "start")):
		await dialogue_player.finished


func _show_card(ending_entry: Dictionary) -> void:
	card_title.text = String(ending_entry.get("name", result))
	card_text.text = build_card_text(result)
	card_panel.visible = true
	card_panel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(card_panel, "modulate:a", 1.0, fade_duration)
	title_button.grab_focus()
	card_shown.emit(result, card_text.text)
	await title_button.pressed
	title_button.disabled = true


func _finish_ending() -> void:
	GameState.start_new_game()
	ending_finished.emit()
	black_screen.visible = true
	var fade_out := create_tween()
	fade_out.tween_property(black_screen, "color:a", 1.0, fade_duration)
	await fade_out.finished
	get_tree().change_scene_to_file(title_scene_path)
