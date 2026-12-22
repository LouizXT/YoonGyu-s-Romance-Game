extends Node
## 세이브·로드 (#79). autoload. 자세한 구조는 docs/SAVE.md.
##
## 핵심은 "체크포인트"다. 각 시간대(평일·주말)나 씬(본편·엔딩)이 시작될 때 그 처음의 상태를 복사해 두고(mark_checkpoint),
## 저장은 언제 누르든 그 체크포인트를 쓴다. 장면 도중의 GameState 를 그대로 저장하면 불러와서 장면을 다시 볼 때
## 호감도가 두 번 오르기 때문이다.
##
## 칸은 자동(auto) 1개와 직접 저장 3개(slot_1~3). 파일은 save_dir 아래 <칸 id>.json.
## 불러오기는 파일을 모두 검증한 뒤에만 GameState·음악·씬을 바꾼다.

## 직접 저장이 끝났을 때 낸다. ok 가 false 면 파일을 쓰지 못한 것이다 (원래 파일은 그대로).
signal saved(slot_id: String, ok: bool)
## 불러오기가 끝났을 때(씬 전환을 시작한 직후) 낸다.
signal loaded(slot_id: String)
## 불러오지 못했을 때 낸다. 이때 GameState·음악·씬은 바뀌지 않는다.
signal load_failed(slot_id: String, reason: String)

## 저장 파일 형식 버전. 이보다 높은 파일은 불러오지 않는다.
const FORMAT_VERSION: int = 1
const SLOT_AUTO: String = "auto"
const SLOT_IDS: Array[String] = ["auto", "slot_1", "slot_2", "slot_3"]
const MANUAL_SLOT_IDS: Array[String] = ["slot_1", "slot_2", "slot_3"]
## 불러올 수 있는 씬은 이 폴더 아래의 .tscn 뿐이다.
const SCENE_DIR: String = "res://scenes/"
const DEFAULT_SAVE_DIR: String = "user://saves"
## 화면에 호감도를 보여 줄 캐릭터
const DISPLAY_CHARACTER: String = "eunbyeol"

## 칸 상태 (read_slot 이 돌려주는 "status")
const STATUS_EMPTY: String = "empty"
const STATUS_OK: String = "ok"
const STATUS_BROKEN: String = "broken"
const STATUS_NEWER: String = "newer"

## 저장 폴더. 테스트는 다른 폴더로 바꿔 플레이어의 실제 저장을 건드리지 않는다.
var save_dir: String = DEFAULT_SAVE_DIR

## 마지막 체크포인트. 비어 있으면 저장·메뉴를 쓸 수 없다 (타이틀 등).
var _checkpoint: Dictionary = {}
## 불러오기가 다음 씬에 넘기는 진행 정보와 그 씬 경로 (take_progress 참고)
var _progress: Dictionary = {}
var _progress_scene: String = ""


# --- 체크포인트 ---

## 지금 시점을 체크포인트로 남긴다. 상태는 GameState 의 깊은 복사라, 이후 GameState 가 바뀌어도 변하지 않는다.
##   scene_path: 불러오면 열 씬 (res://scenes/…)
##   label: 저장 칸에 보일 위치 (예: "화요일 점심")
##   progress: 씬별 진행 정보 (주말의 칸 번호·activity_log 등). 불러오면 take_progress() 로 씬이 받는다.
##   start_title: 대사 씬이 시작할 대본 제목 ("" = 씬 기본값)
##   auto_save: true 면 자동 저장 칸에도 쓴다
func mark_checkpoint(scene_path: String, label: String, progress: Dictionary = {}, start_title: String = "", auto_save: bool = false) -> void:
	if scene_path == "":
		return
	_checkpoint = {
		"scene": scene_path,
		"label": label,
		"state": GameState.to_dict(),
		"progress": progress.duplicate(true),
		"start_title": start_title,
		"music": SoundManager.get_music_path(),
	}
	# 새 씬이 시작했으니, 불러오기가 넘기려던 진행 정보가 남아 있더라도 이 씬 것이 아니면 버린다
	_progress = {}
	_progress_scene = ""
	if auto_save:
		_write_slot(SLOT_AUTO)


func has_checkpoint() -> bool:
	return not _checkpoint.is_empty()


## 체크포인트를 비운다. 타이틀·제작진처럼 저장할 게 없는 화면이 부른다. 일시정지 메뉴가 열리지 않게 된다.
func clear_checkpoint() -> void:
	_checkpoint = {}
	_progress = {}
	_progress_scene = ""


## 체크포인트의 복사본 (고쳐도 원본은 그대로).
func get_checkpoint() -> Dictionary:
	return _checkpoint.duplicate(true)


## 불러오기가 scene_path 씬에 넘긴 진행 정보를 돌려주고 비운다. 다른 씬이 부르면 빈 Dictionary.
## 씬이 _ready 에서 한 번 부른다. 일반 진행(불러오기가 아닌)에서는 항상 비어 있다.
func take_progress(scene_path: String) -> Dictionary:
	var result: Dictionary = _progress if _progress_scene == scene_path else {}
	_progress = {}
	_progress_scene = ""
	return result


# --- 저장 ---

## 체크포인트를 직접 저장 칸(slot_1~3)에 쓴다. 쓰지 못하면 false (원래 파일은 그대로).
func save_to_slot(slot_id: String) -> bool:
	var ok := MANUAL_SLOT_IDS.has(slot_id) and has_checkpoint() and _write_slot(slot_id)
	saved.emit(slot_id, ok)
	return ok


func _slot_path(slot_id: String) -> String:
	return save_dir.path_join("%s.json" % slot_id)


## 체크포인트를 칸 파일에 쓴다. 임시 파일에 다 쓴 뒤 이름을 바꿔, 중간에 실패해도 원래 파일이 남는다.
func _write_slot(slot_id: String) -> bool:
	if not has_checkpoint():
		return false
	var file_data := {
		"version": FORMAT_VERSION,
		"saved_at": Time.get_datetime_string_from_system(false, true).substr(0, 16),
		# 플래그의 정수·불리언·실수 타입이 그대로 돌아오도록 Godot 의 JSON 변환을 쓴다
		"checkpoint": JSON.from_native(_checkpoint, false),
	}
	var make_dir_error := DirAccess.make_dir_recursive_absolute(save_dir)
	if make_dir_error != OK:
		push_warning("SaveManager: 저장 폴더를 만들지 못했습니다 (%s): %s" % [save_dir, error_string(make_dir_error)])
		return false
	var path := _slot_path(slot_id)
	var temp_path := path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_warning("SaveManager: 임시 파일을 열지 못했습니다 (%s): %s" % [temp_path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(file_data, "\t"))
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(temp_path)
		push_warning("SaveManager: 저장 파일을 쓰지 못했습니다 (%s): %s" % [temp_path, error_string(write_error)])
		return false
	var rename_error := DirAccess.rename_absolute(temp_path, path)
	if rename_error != OK:
		DirAccess.remove_absolute(temp_path)
		push_warning("SaveManager: 저장 파일 이름을 바꾸지 못했습니다 (%s): %s" % [path, error_string(rename_error)])
		return false
	return true


# --- 읽기 ---

## 칸 파일을 읽어 검증한다. {"status": STATUS_*, "reason": 사유, "saved_at": 문자열, "checkpoint": 검증을 통과한 체크포인트}.
## 상태·씬을 바꾸지 않는다.
func read_slot(slot_id: String) -> Dictionary:
	var result := {"status": STATUS_EMPTY, "reason": "", "saved_at": "", "checkpoint": {}}
	if not SLOT_IDS.has(slot_id):
		return _slot_error(result, STATUS_BROKEN, "알 수 없는 칸")
	var path := _slot_path(slot_id)
	if not FileAccess.file_exists(path):
		return result
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		return _slot_error(result, STATUS_BROKEN, "빈 파일")
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return _slot_error(result, STATUS_BROKEN, "읽을 수 없는 파일")
	var file_data: Dictionary = json.data
	# 버전은 나머지 내용을 읽기 전에 본다. 더 새로운 파일은 형식을 모르니 내용을 해석하지 않는다.
	var version = file_data.get("version")
	if not (version is float or version is int) or version != floorf(float(version)) or version < 1:
		return _slot_error(result, STATUS_BROKEN, "버전 정보 없음")
	if version > FORMAT_VERSION:
		return _slot_error(result, STATUS_NEWER, "더 새로운 버전의 저장 파일")
	result["saved_at"] = String(file_data.get("saved_at", "")) if file_data.get("saved_at") is String else ""
	var encoded = file_data.get("checkpoint")
	# to_native 는 형식이 틀리면 오류 로그를 남기므로, 알려진 모양일 때만 부른다
	if not (encoded is Dictionary and encoded.get("type") == "Dictionary" and encoded.get("args") is Array):
		return _slot_error(result, STATUS_BROKEN, "체크포인트 형식 오류")
	var checkpoint = JSON.to_native(encoded, false)
	if not checkpoint is Dictionary:
		return _slot_error(result, STATUS_BROKEN, "체크포인트 해석 실패")
	var problem := _validate_checkpoint(checkpoint)
	if problem != "":
		return _slot_error(result, STATUS_BROKEN, problem)
	result["status"] = STATUS_OK
	result["checkpoint"] = checkpoint
	return result


func _slot_error(result: Dictionary, status: String, reason: String) -> Dictionary:
	result["status"] = status
	result["reason"] = reason
	return result


## 체크포인트 내용 검증. 문제가 없으면 "", 있으면 사유.
func _validate_checkpoint(cp: Dictionary) -> String:
	for key in ["scene", "label", "start_title", "music"]:
		if not cp.get(key) is String:
			return "항목 오류: %s" % key
	for key in ["state", "progress"]:
		if not cp.get(key) is Dictionary:
			return "항목 오류: %s" % key
	var scene: String = cp["scene"]
	if not scene.begins_with(SCENE_DIR) or not scene.ends_with(".tscn") or scene.contains(".."):
		return "씬 경로가 올바르지 않음"
	if not ResourceLoader.exists(scene):
		return "씬을 찾을 수 없음"
	var music: String = cp["music"]
	if music != "" and not (music.begins_with("res://") and not music.contains("..")):
		return "음악 경로가 올바르지 않음"
	var state: Dictionary = cp["state"]
	for key in ["affection", "week_start_affection", "flags"]:
		if state.has(key) and not state[key] is Dictionary:
			return "상태 오류: %s" % key
	for key in ["affection", "flags", "day", "time_slot"]:
		if not state.has(key):
			return "상태 항목 없음: %s" % key
	for key in ["affection", "week_start_affection"]:
		var values: Dictionary = state.get(key, {})
		for id in values:
			if not id is String or not (values[id] is int or values[id] is float):
				return "상태 오류: %s" % key
	for key in state["flags"]:
		if not key is String:
			return "상태 오류: flags"
	for key in ["day", "time_slot"]:
		if not state[key] is int or state[key] < 0:
			return "상태 오류: %s" % key
	if state.has("appointment") and not state["appointment"] is String:
		return "상태 오류: appointment"
	if state.has("appointment_done") and not state["appointment_done"] is bool:
		return "상태 오류: appointment_done"
	var slot_count: int = GameState.get_slot_ids_for_day(state["day"]).size()
	if state["time_slot"] >= slot_count:
		return "상태 오류: time_slot"
	return _validate_progress(cp["progress"])


## 진행 정보(progress)는 비어 있거나, 주말 단계의 {"phase", "slot", "activity_log"} 꼴이다.
func _validate_progress(progress: Dictionary) -> String:
	if progress.is_empty():
		return ""
	if not progress.get("phase") is String:
		return "진행 정보 오류: phase"
	if progress.has("slot") and not (progress["slot"] is int and progress["slot"] >= 0):
		return "진행 정보 오류: slot"
	if progress.has("activity_log"):
		if not progress["activity_log"] is Array:
			return "진행 정보 오류: activity_log"
		for entry in progress["activity_log"]:
			if not (entry is Array and entry.size() == 2 and entry[0] is String and entry[1] is String):
				return "진행 정보 오류: activity_log"
	return ""


## 저장 칸 화면에 보일 정보. {"id", "status", "reason", "label", "affection", "saved_at"}.
func get_slot_info(slot_id: String) -> Dictionary:
	var read := read_slot(slot_id)
	var info := {
		"id": slot_id,
		"status": read["status"],
		"reason": read["reason"],
		"label": "",
		"affection": 0,
		"saved_at": read["saved_at"],
	}
	if read["status"] == STATUS_OK:
		var cp: Dictionary = read["checkpoint"]
		info["label"] = cp["label"]
		info["affection"] = int(cp["state"].get("affection", {}).get(DISPLAY_CHARACTER, 0))
	return info


## 비어 있지 않은 칸(깨진 칸 포함)이 하나라도 있는가. 타이틀의 "이어하기"를 켤지 정한다.
func has_any_save() -> bool:
	for slot_id in SLOT_IDS:
		if slot_has_file(slot_id):
			return true
	return false


## 그 칸에 파일이 있는가 (깨졌어도 true).
func slot_has_file(slot_id: String) -> bool:
	return SLOT_IDS.has(slot_id) and FileAccess.file_exists(_slot_path(slot_id))


# --- 불러오기 ---

## 칸을 불러온다. 파일 검증이 모두 끝난 뒤에만 일시정지를 풀고 GameState·음악·씬을 바꾼다.
## 불러올 수 없으면 아무것도 바꾸지 않고 false 를 돌려준다(load_failed 시그널).
func load_from_slot(slot_id: String) -> bool:
	var read := read_slot(slot_id)
	if read["status"] != STATUS_OK:
		var reason: String = read["reason"] if read["reason"] != "" else "비어 있는 칸"
		push_warning("SaveManager: %s 를 불러올 수 없습니다: %s" % [slot_id, reason])
		load_failed.emit(slot_id, reason)
		return false
	var cp: Dictionary = read["checkpoint"]

	# 여기부터 되돌릴 수 없다
	get_tree().paused = false
	GameState.from_dict(cp["state"])
	# 남은 효과음·볼륨 페이드를 정리하고 음악을 복원한다. 남아 있던 next_start_title 은 저장된 값으로 덮어써서 다른 씬에 새지 않게 한다
	SoundManager.reset_audio(cp["music"])
	SoundManager.next_start_title = cp["start_title"]
	_checkpoint = cp.duplicate(true)
	_progress = cp["progress"].duplicate(true)
	_progress_scene = cp["scene"]
	var error := SoundManager.change_scene_instant(cp["scene"])
	if error != OK:
		push_error("SaveManager: 씬을 열지 못했습니다 (%s): %s" % [cp["scene"], error_string(error)])
	loaded.emit(slot_id)
	return true
