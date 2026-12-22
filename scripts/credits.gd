extends Control

# 스탭롤이 끝나거나 스킵할 때 돌아갈 타이틀 씬 (uid로 지정)
@export_file("*.tscn") var title_scene_path: String = "uid://drpab4dxnl265"
# 명단이 아래에서 위로 다 지나가는 데 걸리는 시간(초). 인스펙터에서 조절 가능.
@export var scroll_duration: float = 20.0
# 스크롤 시작 전 잠깐 대기
@export var start_delay: float = 1.0
# 마지막 줄이 화면 위로 완전히 사라진 뒤 남길 여백(px)
@export var end_padding: float = 200.0

@onready var credits_label: Label = $CreditsLabel

var _leaving: bool = false

func _ready() -> void:
	SaveManager.clear_checkpoint() # 제작진 화면에서는 일시정지 메뉴를 열지 않는다 (#79)
	var viewport_size := get_viewport_rect().size

	# 라벨을 화면 폭에 맞춰 가운데 정렬되도록 배치
	credits_label.position.x = 0.0
	credits_label.size.x = viewport_size.x

	# 콘텐츠 크기가 반영되도록 한 프레임 대기 후 높이 계산
	await get_tree().process_frame
	var text_height := credits_label.get_minimum_size().y

	var start_y := viewport_size.y                  # 화면 아래에서 시작
	var end_y := -text_height - end_padding         # 완전히 위로 사라질 때까지
	credits_label.position.y = start_y

	if start_delay > 0.0:
		await get_tree().create_timer(start_delay).timeout

	var tween := create_tween()
	tween.tween_property(credits_label, "position:y", end_y, scroll_duration)
	tween.finished.connect(_return_to_title)

func _input(event: InputEvent) -> void:
	# 재생 중 클릭 또는 확인키로 즉시 스킵
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed):
		_return_to_title()

func _return_to_title() -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().change_scene_to_file(title_scene_path)
