extends VideoStreamPlayer

# 다음에 넘어갈 씬의 경로를 여기에 적거나, 인스펙터 창에서 직접 지정하세요.
@export_file("*.tscn") var next_scene_path: String

func _ready():
	# 스크립트가 시작되면 'finished' 신호를 _on_finished 함수에 연결합니다.
	# (에디터의 노드 탭에서 직접 연결해도 되지만, 코드로 하는 게 더 편할 때가 많습니다)
	finished.connect(_on_finished)
	
	# 영상 자동 재생 (필요 없으면 지우셔도 됩니다)
	autoplay = true

func _on_finished():
	# 0.5초(1.5s) 동안 대기합니다.
	await get_tree().create_timer(1.5).timeout
	
	# 다음 씬으로 전환합니다.
	if next_scene_path:
		get_tree().change_scene_to_file(next_scene_path)
	else:
		print("오류: 다음 씬 경로가 설정되지 않았습니다!")
