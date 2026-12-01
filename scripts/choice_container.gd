extends VBoxContainer
## 선택지 묶음 (#62): 선택지가 보이는 동안 화면 전체를 살짝 어둡게 깐다.
## 씬 트리에서 대화창보다 앞(위)에 두어, 질문 대사가 남은 대화창은 어두워지지 않게 한다.

@export var dim_color: Color = Color(0.04, 0.03, 0.07, 0.45)


func _draw() -> void:
	# 컨테이너 위치와 상관없이 화면 전체를 덮는다
	draw_set_transform_matrix(get_global_transform().affine_inverse())
	draw_rect(get_viewport_rect(), dim_color)
