extends Control
## 한 씬 안에서 진행하는 단계(평일·주말·엔딩)의 공통 동작 (#85).
## weekday_loop.gd, weekend.gd, ending.gd 가 extends "res://scripts/stage.gd" 로 상속한다.
## JSON 읽기, 장면 재생, 화면 페이드 인·아웃과 씬 전환을 여기서 한다.
## 씬에는 DialoguePlayer 와 BlackScreen 노드가 있어야 한다.

@export var fade_duration: float = 0.6
## 이 씬에서 틀 배경음악. 비워 두면 앞 씬의 음악이 이어진다 (scene_music.gd 와 같은 규칙). (#87)
@export var scene_music: AudioStream

@onready var dialogue_player: Control = $DialoguePlayer
@onready var black_screen: ColorRect = $BlackScreen


## 씬이 열리면 scene_music 을 튼다. 상속한 씬의 _ready() 첫 줄에서 super() 로 부른다.
## 체크포인트에 새 음악이 기록되도록 mark_checkpoint 보다 먼저 불러야 한다.
func _ready() -> void:
	if scene_music:
		SoundManager.play_music(scene_music)


## JSON 파일을 읽는다. 읽지 못하거나 Dictionary 가 아니면 빈 Dictionary.
static func load_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		push_error("stage: JSON 파일을 읽지 못했습니다: %s" % path)
		return {}
	var data = JSON.parse_string(text)
	if not data is Dictionary:
		push_error("stage: JSON 파일 형식이 잘못됐습니다: %s" % path)
		return {}
	return data


## 장면 하나({"dialogue": 경로, "title": 제목})를 재생하고 끝날 때까지 기다린다.
func play_scene(scene_entry: Dictionary) -> void:
	var resource: DialogueResource = load(scene_entry.get("dialogue", ""))
	if resource == null:
		push_error("%s: 대본을 불러오지 못했습니다: %s" % [name, scene_entry])
		return
	if dialogue_player.play(resource, scene_entry.get("title", "start")):
		await dialogue_player.finished


## 검은 화면에서 밝아진다. 끝나면 검은 화면을 숨긴다.
func fade_in() -> void:
	black_screen.visible = true
	black_screen.color.a = 1.0
	var tween := create_tween()
	tween.tween_property(black_screen, "color:a", 0.0, fade_duration)
	await tween.finished
	black_screen.visible = false


## 화면이 어두워진 뒤 scene_path 씬으로 바꾼다. 경로가 비어 있으면 경고만 하고 바꾸지 않는다.
func fade_out_to(scene_path: String) -> void:
	black_screen.visible = true
	var tween := create_tween()
	tween.tween_property(black_screen, "color:a", 1.0, fade_duration)
	await tween.finished
	if scene_path == "":
		push_warning("%s: 넘어갈 씬 경로가 비어 있습니다" % name)
		return
	get_tree().change_scene_to_file(scene_path)
