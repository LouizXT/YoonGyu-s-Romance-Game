extends Button

@export var prologue_scene_path: String = "res://scenes/scene1.tscn"
# 버튼 아래에 추가한 ColorRect를 가리킵니다.
@onready var fade_rect: ColorRect = $ColorRect 

func _ready():
	# 초기 상태 확인 (투명하게 시작)
	fade_rect.modulate.a = 0
	self.pressed.connect(_on_start_button_pressed)

func _on_start_button_pressed():
	# 1. 클릭 중복 방지 (버튼 비활성화)
	self.disabled = true
	# 새 게임: 호감도·플래그를 비우고 시작 호감도를 넣는다 (#55)
	GameState.start_new_game()
	
	# 2. 페이드 아웃 효과 (0.5초 동안 검은색으로)
	var tween = create_tween()
	tween.tween_property(fade_rect, "modulate:a", 1.0, 0.5)
	
	# 3. 1.5초 대기 (페이드 0.5초 + 추가 대기 1.0초)
	await get_tree().create_timer(1.5).timeout
	
	# 4. 씬 전환
	var error = get_tree().change_scene_to_file(prologue_scene_path)
	
	if error != OK:
		print("씬 전환 실패! 경로를 다시 확인해주세요: ", prologue_scene_path)
		# 실패 시 버튼 다시 활성화 및 페이드 복구
		self.disabled = false
		fade_rect.modulate.a = 0
