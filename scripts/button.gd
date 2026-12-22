extends Button

@export var prologue_scene_path: String = "res://scenes/scene1.tscn"
# 버튼 아래에 추가한 ColorRect를 가리킵니다.
@onready var fade_rect: ColorRect = $ColorRect 
# 새 게임 확인 창이 떠 있다 (#79)
var _asking: bool = false

func _ready():
	# 초기 상태 확인 (투명하게 시작)
	fade_rect.modulate.a = 0
	self.pressed.connect(_on_start_button_pressed)

func _on_start_button_pressed():
	# 자동 저장이 있으면 새로 시작해도 되는지 먼저 확인한다 (#79). 새 게임이 진행되면 자동 저장 칸이 덮어써진다.
	# 확인 창·저장 칸 화면이 떠 있는 동안에는 뒤의 버튼을 누를 수 없다
	if _asking or PauseMenu.is_open() or PauseMenu.confirm_dialog.is_asking():
		return
	if SaveManager.slot_has_file(SaveManager.SLOT_AUTO):
		_asking = true
		var yes: bool = await PauseMenu.confirm("자동 저장이 있습니다.\n새로 시작하면 자동 저장이 새 게임으로 덮어써집니다.\n새로 시작할까요?", "새로 시작", "취소")
		_asking = false
		if not yes:
			return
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
