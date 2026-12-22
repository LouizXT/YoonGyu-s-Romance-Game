extends RefCounted
## 테스트가 플레이어의 실제 저장(user://saves)을 건드리지 않도록 저장 폴더를 테스트 전용으로 바꾸는 도구 (#79).
## 씬을 실제로 여는 테스트는 시작할 때 use(), 끝날 때 cleanup() 을 부른다.
## SaveManager 는 autoload 라 여기서 preload 하지 않고 이름으로 찾는다.

const PREFIX: String = "user://test_saves_"


static func use(tree: SceneTree, name: String) -> void:
	var save_manager: Node = tree.root.get_node("SaveManager")
	save_manager.save_dir = PREFIX + name
	clear(tree)


## 테스트 저장 폴더 안의 파일만 지운다 (폴더는 남긴다).
static func clear(tree: SceneTree) -> void:
	var dir_path: String = tree.root.get_node("SaveManager").save_dir
	if not dir_path.begins_with(PREFIX):
		return # 안전장치: 테스트 폴더가 아니면 아무것도 지우지 않는다
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	for file in DirAccess.get_files_at(dir_path):
		DirAccess.remove_absolute(dir_path.path_join(file))


## 테스트가 끝날 때 `await` 로 부른다. 열려 있는 씬을 치우고, 그 씬이 같은 프레임에 마저 쓸 수 있는 자동 저장이
## 끝나도록 두 프레임 기다린 뒤 테스트 저장 폴더를 비우고 폴더도 지운다.
## 저장 폴더를 실제 위치로 되돌리지 않는다 — 프로세스가 곧 끝나고, 혹시 더 쓰더라도 플레이어의 저장이 아니라 테스트 폴더에 쓰이게 하기 위해서다.
static func cleanup(tree: SceneTree) -> void:
	var save_manager: Node = tree.root.get_node("SaveManager")
	save_manager.clear_checkpoint()
	if tree.current_scene:
		tree.current_scene.queue_free()
		tree.current_scene = null
	await tree.process_frame
	await tree.process_frame
	var dir_path: String = save_manager.save_dir
	if dir_path.begins_with(PREFIX):
		clear(tree)
		DirAccess.remove_absolute(dir_path)
