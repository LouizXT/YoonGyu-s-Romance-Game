extends ParallaxLayer

# 상단 변수 선언 부분에서 바로 경로를 지정합니다.
@export var next_scene_path : String = "res://scenes/game.tscn" # <--- 본인의 실제 파일 경로로 수정

# 인트로 영상은 Ogg Theora(.ogv)만 재생된다. MP4/WebM은 확장자만 바꿔도 재생되지 않는다.
@onready var video_player: VideoStreamPlayer = $VideoStreamPlayer
@onready var audio_player = $AudioStreamPlayer

func _ready():
	SaveManager.clear_checkpoint() # 인트로에서는 일시정지 메뉴를 열지 않는다 (#79)
	# 1. 영상 종료 시그널 연결
	video_player.finished.connect(_on_intro_finished)

	# 2. 재생 시작
	video_player.play()
	audio_player.play()

func _on_intro_finished():
	# 영상이 끝난 직후 실행되는 함수
	print("인트로 영상 종료. 1.5초 대기 시작...")
	
	# 3. 1.5초 동안 대기 (await 사용)
	await get_tree().create_timer(1.5).timeout
	
	# 4. 다음 씬으로 전환
	_change_scene()

func _change_scene():
	if next_scene_path != "":
		get_tree().change_scene_to_file(next_scene_path)
	else:
		print("오류: 다음 씬 경로가 설정되지 않았습니다.")
