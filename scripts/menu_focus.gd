class_name MenuFocus
## 메뉴의 키보드 포커스가 메뉴 밖(타이틀 버튼이나 일시정지된 게임 화면)으로 빠져나가지 않게 한다. (#79)
## 컨트롤들을 위아래로 한 줄에 놓고, 맨 위에서 위로 가면 맨 아래로, 맨 아래에서 아래로 가면 맨 위로 이어 준다.
## 좌우 이동은 제자리다. horizontal 이 true 면 위아래와 좌우를 바꿔 가로 한 줄로 이어 준다.


static func ring(controls: Array, horizontal: bool = false) -> void:
	var items: Array = controls.filter(func(c): return c is Control and c.focus_mode != Control.FOCUS_NONE)
	for i in items.size():
		var control: Control = items[i]
		var prev: Control = items[(i - 1 + items.size()) % items.size()]
		var next: Control = items[(i + 1) % items.size()]
		var prev_path: NodePath = control.get_path_to(prev)
		var next_path: NodePath = control.get_path_to(next)
		var self_path: NodePath = control.get_path_to(control)
		if horizontal:
			control.focus_neighbor_left = prev_path
			control.focus_neighbor_right = next_path
			control.focus_neighbor_top = self_path
			control.focus_neighbor_bottom = self_path
		else:
			control.focus_neighbor_top = prev_path
			control.focus_neighbor_bottom = next_path
			control.focus_neighbor_left = self_path
			control.focus_neighbor_right = self_path
		control.focus_previous = prev_path
		control.focus_next = next_path
