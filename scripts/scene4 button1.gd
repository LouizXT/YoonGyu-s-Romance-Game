extends Button

# 인스펙터에서 설정할 변수들
@export_file("*.tscn") var next_scene_path: String # 이동할 씬 파일 (.tscn)
@export var black_screen: ColorRect # 씬 트리에 있는 BlackScreen 노드를 여기에 할당하세요
@export var fade_duration: float = 1.0 # 검은 화면이 어두워지는 속도 (초)
@export var wait_time: float = 1.5 # 클릭 후 씬 전환까지 기다리는 총 시간 (초)

func _ready():
	# 버튼 클릭 시그널 연결
	self.pressed.connect(_on_button_pressed)

func _on_button_pressed():
	# 1. 검은 화면이 할당되어 있는지 확인
	if black_screen:
		# 화면 맨 앞으로 가져오기 (가려지지 않게)
		black_screen.z_index = 100 
		black_screen.visible = true
		black_screen.color.a = 0.0 # 투명에서 시작
		
		# 2. 페이드 인 애니메이션 (점점 어두워짐)
		var tween = create_tween()
		tween.tween_property(black_screen, "color:a", 1.0, fade_duration)
	
	# 3. 1.5초 대기 후 씬 전환
	# 페이드 애니메이션과 상관없이 클릭 후 정확히 wait_time 뒤에 넘어갑니다.
	await get_tree().create_timer(wait_time).timeout
	
	# 4. 씬 전환 실행
	if next_scene_path != "res://scenes/scene4-1.tscn":
		get_tree().change_scene_to_file(next_scene_path)
	else:
		print("오류: 이동할 씬 경로가 비어있습니다!")
