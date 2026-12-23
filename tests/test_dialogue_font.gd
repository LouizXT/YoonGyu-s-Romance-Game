extends SceneTree
## 대사 폰트(주아체, #111) 헤드리스 테스트.
##
## 실행: godot --headless --path . --script tests/test_dialogue_font.gd
## 하나라도 실패하면 종료 코드 1로 끝난다.
##
## 테마 기본 폰트·타이틀·제작진이 ui/dialogue_font.tres를 쓰는지,
## 대본과 화면에 쓰는 모든 글자가 게임에 든 폰트(주아체와 fallbacks)에 있는지 확인한다.
## 글자 폭이 0인 글자도 없는 글자로 본다.
## 글자가 없으면 실행하는 PC의 시스템 폰트로 나오므로, 없는 글자와 그 글자가 든 파일을 알려 주고 실패한다.

const FONT_PATH: String = "res://ui/dialogue_font.tres"
const JUA_PATH: String = "res://ui/fonts/Jua-Regular.ttf"
const THEME_PATH: String = "res://ui/dialogue_theme.tres"
## 게임 폰트에 없지만 대본이 이미 쓰고 있어 시스템 폰트로 나오는 글자. 스토리 내용이라 이 이슈(#111)에서는 바꾸지 않았다.
## 글자를 바꾸거나 폰트에 추가하면 여기서 뺀다. (scene5.dialogue 4줄 "그⬈⬈렇게")
const KNOWN_MISSING: Array[int] = [0x2B08]
const SKIP_DIRS: Array[String] = [".godot", ".git", "addons", "docs", "tests"]

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var font: Font = _test_font_resource()
	_test_users()
	if font != null:
		_test_glyphs(font)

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


func _test_font_resource() -> Font:
	print("[dialogue_font.tres]")
	var font := load(FONT_PATH) as FontVariation
	_check(font != null, "dialogue_font.tres가 FontVariation으로 로드됨")
	if font == null:
		return null
	_check(font.base_font != null and font.base_font.resource_path == JUA_PATH, "base_font가 주아체(%s)" % JUA_PATH)
	_check(font.fallbacks.size() == 2, "fallbacks가 2개(대사 텍스트.ttf, 씬 대화창 라벨 폰트.ttf)")
	if font.fallbacks.size() == 2:
		_check(font.fallbacks[0].resource_path.ends_with("/대사 텍스트.ttf"), "fallbacks[0]이 대사 텍스트.ttf")
		_check(font.fallbacks[1].resource_path.ends_with("/씬 대화창 라벨 폰트.ttf"), "fallbacks[1]이 씬 대화창 라벨 폰트.ttf")
	return font


func _test_users() -> void:
	print("[폰트를 쓰는 곳]")
	var theme := load(THEME_PATH) as Theme
	_check(theme != null and theme.default_font != null and theme.default_font.resource_path == FONT_PATH, "테마 기본 폰트가 dialogue_font.tres")
	for scene_path in ["res://scenes/title.tscn", "res://scenes/제작진.tscn"]:
		var text: String = _read_text(scene_path)
		_check(text.contains(FONT_PATH), scene_path + "가 dialogue_font.tres를 참조함")
		_check(not text.contains("대사 텍스트.ttf"), scene_path + "가 대사 텍스트.ttf를 직접 가리키지 않음")
		var packed := load(scene_path) as PackedScene
		_check(packed != null, scene_path + " 로드됨")
		if packed == null:
			continue
		var root: Node = packed.instantiate()
		var checked: int = 0
		var wrong: Array[String] = []
		for node in _all_nodes(root):
			if node is Label or node is RichTextLabel or node is Button:
				var f: Font = node.get_theme_font("font") if not node is RichTextLabel else node.get_theme_font("normal_font")
				if node.has_theme_font_override("font") or node.has_theme_font_override("normal_font"):
					checked += 1
					if f == null or f.resource_path != FONT_PATH:
						wrong.append(str(root.get_path_to(node)))
		root.free()
		_check(wrong.is_empty() and checked > 0, "%s의 폰트 지정 %d곳이 모두 dialogue_font.tres %s" % [scene_path, checked, str(wrong)])


func _all_nodes(node: Node) -> Array[Node]:
	var out: Array[Node] = [node]
	for child in node.get_children():
		out.append_array(_all_nodes(child))
	return out


func _test_glyphs(font: Font) -> void:
	print("[쓰는 글자가 폰트에 있는지]")
	var sources: Dictionary = {} # 글자(int) -> 처음 나온 곳
	var files: Array[String] = []
	_collect_files("res://", files)
	var scanned: int = 0
	for path in files:
		var ext: String = path.get_extension()
		var text: String = ""
		match ext:
			"dialogue", "gd":
				text = _drop_comment_lines(_read_text(path))
			"json":
				text = _json_strings(_read_text(path))
			"tscn":
				text = _scene_texts(_read_text(path))
			_:
				continue
		scanned += 1
		_add_chars(text, path, sources)
	_check(scanned > 0 and not sources.is_empty(), "검사한 파일 %d개, 글자 %d종" % [scanned, sources.size()])
	var missing: Array[String] = []
	for code in sources:
		# 폰트에 등록만 되고 모양이 비어 있는 글자(폭 0, 예: "—")도 없는 글자로 본다
		if not font.has_char(code) or font.get_char_size(code, 30).x <= 0.0:
			if KNOWN_MISSING.has(code):
				print("  note - 알려진 예외(시스템 폰트로 나옴): '%s'(U+%04X) ← %s" % [char(code), code, sources[code]])
				continue
			missing.append("'%s'(U+%04X) ← %s" % [char(code), code, sources[code]])
	missing.sort()
	_check(missing.is_empty(), "모든 글자가 폰트에 있음")
	for entry in missing:
		printerr("         없는 글자: " + entry)


func _add_chars(text: String, path: String, sources: Dictionary) -> void:
	for i in text.length():
		var code: int = text.unicode_at(i)
		if code <= 32 or code == 127 or sources.has(code):
			continue
		sources[code] = path


func _drop_comment_lines(text: String) -> String:
	var kept: PackedStringArray = []
	for line in text.split("\n"):
		if not line.strip_edges().begins_with("#"):
			kept.append(line)
	return "\n".join(kept)


## JSON에서 문자열 값만 모은다. 키와 "_comment"는 화면에 나오지 않으므로 뺀다.
func _json_strings(text: String) -> String:
	var data: Variant = JSON.parse_string(text)
	var out: PackedStringArray = []
	_walk_json(data, out)
	return "\n".join(out)


func _walk_json(value: Variant, out: PackedStringArray) -> void:
	if value is String:
		out.append(value)
	elif value is Array:
		for item in value:
			_walk_json(item, out)
	elif value is Dictionary:
		for key in value:
			if key != "_comment":
				_walk_json(value[key], out)


## .tscn에서 text = "..." 줄만 모은다.
func _scene_texts(text: String) -> String:
	var out: PackedStringArray = []
	for line in text.split("\n"):
		if line.begins_with("text = "):
			out.append(line.trim_prefix("text = "))
	return "\n".join(out)


func _collect_files(dir_path: String, out: Array[String]) -> void:
	for file_name in DirAccess.get_files_at(dir_path):
		out.append(dir_path.path_join(file_name))
	for dir_name in DirAccess.get_directories_at(dir_path):
		if dir_path == "res://" and SKIP_DIRS.has(dir_name):
			continue
		_collect_files(dir_path.path_join(dir_name), out)


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()
