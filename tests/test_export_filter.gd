extends SceneTree
## 내보내기 제외 목록(#82) 헤드리스 테스트.
##
## 실행: godot --headless --path . --script tests/test_export_filter.gd
## 하나라도 실패하면 종료 코드 1로 끝난다.
##
## export_presets.cfg의 exclude_filter가 가리키는 파일을 게임이 참조하면
## 내보낸 게임에서 파일이 없어 깨지므로, 참조하는 파일과 제외된 파일을 알려 주고 실패한다.

const PRESET_PATH: String = "res://export_presets.cfg"
const SKIP_DIRS: Array[String] = [".godot", ".git", "addons", "docs", "tests"]
const REFERENCE_EXTENSIONS: Array[String] = ["tscn", "tres", "gd", "json", "dialogue"]
## 번역 추출용 목록이라 게임 실행과 무관한 project.godot 줄
const IGNORED_PROJECT_LINE: String = "locale/translations_pot_files"
## 파일 존재 확인(오타 방지)에서 빼는 패턴
const NO_FILE_CHECK_PATTERNS: Array[String] = ["tests/*"]

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var patterns: Array[String] = _load_patterns()
	if patterns.is_empty():
		_check(false, "export_presets.cfg에서 exclude_filter를 읽지 못했거나 비어 있음")
	else:
		var files: Array[String] = []
		_collect_files("res://", files)
		_test_patterns_match_files(patterns, files)
		_test_no_references(patterns, files)

	print("")
	if _failures == 0:
		print("PASS: %d개 검사 모두 통과" % _checks)
	else:
		printerr("FAIL: %d개 검사 중 %d개 실패" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  ok   - " + message)
	else:
		_failures += 1
		printerr("  FAIL - " + message)


func _load_patterns() -> Array[String]:
	var patterns: Array[String] = []
	var cfg := ConfigFile.new()
	if cfg.load(PRESET_PATH) != OK:
		return patterns
	for section in cfg.get_sections():
		if cfg.get_value(section, "name", "") != "Windows Desktop":
			continue
		var raw: String = str(cfg.get_value(section, "exclude_filter", ""))
		for part in raw.split(","):
			var pattern: String = part.strip_edges()
			if not pattern.is_empty():
				patterns.append(pattern)
	return patterns


func _collect_files(dir_path: String, out: Array[String]) -> void:
	for file_name in DirAccess.get_files_at(dir_path):
		out.append(dir_path.path_join(file_name))
	for dir_name in DirAccess.get_directories_at(dir_path):
		if dir_path == "res://" and SKIP_DIRS.has(dir_name):
			continue
		_collect_files(dir_path.path_join(dir_name), out)


## Godot처럼 res:// 있는 경로와 없는 경로를 모두 비교한다.
func _is_excluded(path: String, patterns: Array[String]) -> bool:
	var relative: String = path.trim_prefix("res://")
	for pattern in patterns:
		if path.matchn(pattern) or relative.matchn(pattern):
			return true
	return false


func _test_patterns_match_files(patterns: Array[String], files: Array[String]) -> void:
	print("[제외 패턴이 실제 파일을 가리키는지]")
	for pattern in patterns:
		if NO_FILE_CHECK_PATTERNS.has(pattern):
			continue
		var found: bool = false
		for path in files:
			if path.matchn(pattern) or path.trim_prefix("res://").matchn(pattern):
				found = true
				break
		_check(found, "패턴이 파일을 가리킴: " + pattern)


func _test_no_references(patterns: Array[String], files: Array[String]) -> void:
	print("[제외된 파일을 참조하지 않는지]")
	var excluded_paths: Array[String] = []
	var excluded_uids: Dictionary = {} # uid -> 제외된 파일 경로
	for path in files:
		if path.ends_with(".import") or path.ends_with(".uid"):
			continue
		if not _is_excluded(path, patterns):
			continue
		excluded_paths.append(path)
		var uid: String = _read_import_uid(path + ".import")
		if not uid.is_empty():
			excluded_uids[uid] = path
	_check(not excluded_paths.is_empty(), "제외 대상 파일 %d개 확인" % excluded_paths.size())

	var reference_count: int = 0
	var sources: Array[String] = ["res://project.godot"]
	for path in files:
		if REFERENCE_EXTENSIONS.has(path.get_extension()) and not _is_excluded(path, patterns):
			sources.append(path)
	for source in sources:
		var text: String = _read_text(source)
		if source == "res://project.godot":
			text = _drop_lines(text, IGNORED_PROJECT_LINE)
		for excluded in excluded_paths:
			if text.contains(excluded):
				reference_count += 1
				_check(false, "%s → %s (제외된 파일을 참조함)" % [source, excluded])
		for uid in excluded_uids:
			if text.contains(uid):
				reference_count += 1
				_check(false, "%s → %s (uid로 제외된 파일을 참조함)" % [source, excluded_uids[uid]])
	if reference_count == 0:
		_check(true, "%d개 파일에서 제외 대상 참조 없음" % sources.size())


func _read_import_uid(import_path: String) -> String:
	for line in _read_text(import_path).split("\n"):
		if line.begins_with("uid="):
			return line.substr(4).strip_edges().trim_prefix("\"").trim_suffix("\"")
	return ""


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _drop_lines(text: String, prefix: String) -> String:
	var kept: PackedStringArray = []
	for line in text.split("\n"):
		if not line.begins_with(prefix):
			kept.append(line)
	return "\n".join(kept)
