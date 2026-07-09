extends ParallaxLayer

# 상단 변수 선언 부분에서 바로 경로를 지정합니다.
@export var next_scene_path : String = "res://scenes/game.tscn" # <--- 본인의 실제 파일 경로로 수정

@onready var animation_player = $AnimatedSprite2D
@onready var audio_player = $AudioStreamPlayer

func _ready():
	# 1. 재생 시작
	animation_player.play("intro_video")
	audio_player.play()
	
	# 2. 애니메이션 종료 시그널 연결
	animation_player.animation_finished.connect(_on_intro_finished)

func _on_intro_finished():
	# 애니메이션이 끝난 직후 실행되는 함수
	print("애니메이션 종료. 1.5초 대기 시작...")
	
	# 3. 1.5초 동안 대기 (await 사용)
	await get_tree().create_timer(1.5).timeout
	
	# 4. 다음 씬으로 전환
	_change_scene()

func _change_scene():
	if next_scene_path != "":
		get_tree().change_scene_to_file(next_scene_path)
	else:
		print("오류: 다음 씬 경로가 설정되지 않았습니다.")
