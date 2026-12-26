extends Node
## 설정 (#114). autoload. 배경음악·효과음 음량(0~100)과 전체 화면을 들고, 바뀌면 바로 적용하고 user://settings.cfg 에 저장한다.
## 저장 칸(SaveManager)과는 별개라 게임을 다시 켜도, 다른 칸을 불러와도 유지된다.
##
## 음량은 오디오 버스(BGM·SFX, #87)의 볼륨만 바꾼다. 100 이 0dB 라 건드리지 않으면 소리 크기는 예전과 같다.
## 0 이면 버스를 음소거한다 (linear_to_db(0) 은 -inf 라서 쓰지 않는다. #48).
## SoundManager 의 재생기 볼륨(씬 4 선택지 페이드 등)과는 겹쳐서 곱해진다.

const SECTION: String = "settings"
const DEFAULT_PATH: String = "user://settings.cfg"
const VOLUME_MIN: int = 0
const VOLUME_MAX: int = 100
const BUS_BGM: StringName = &"BGM"
const BUS_SFX: StringName = &"SFX"

## 설정 파일 경로. 테스트가 바꾼다.
var settings_path: String = DEFAULT_PATH
var bgm_volume: int = VOLUME_MAX
var sfx_volume: int = VOLUME_MAX
var fullscreen: bool = false


func _ready() -> void:
	# 시작할 때는 저장된 값이 전체 화면일 때만 창 모드를 건드린다
	reload()


## 설정 파일을 다시 읽어 적용한다. 파일이 없거나 깨졌거나 값이 이상하면 그 값은 기본값이다.
func reload() -> void:
	bgm_volume = VOLUME_MAX
	sfx_volume = VOLUME_MAX
	fullscreen = false
	var config := ConfigFile.new()
	if config.load(settings_path) == OK:
		bgm_volume = _read_volume(config, "bgm_volume")
		sfx_volume = _read_volume(config, "sfx_volume")
		var window_value: Variant = config.get_value(SECTION, "fullscreen", false)
		fullscreen = window_value if typeof(window_value) == TYPE_BOOL else false
	_apply_bus(BUS_BGM, bgm_volume)
	_apply_bus(BUS_SFX, sfx_volume)
	if fullscreen:
		_apply_window()


func set_bgm_volume(value: int) -> void:
	value = clampi(value, VOLUME_MIN, VOLUME_MAX)
	if value == bgm_volume:
		return
	bgm_volume = value
	_apply_bus(BUS_BGM, bgm_volume)
	save()


func set_sfx_volume(value: int) -> void:
	value = clampi(value, VOLUME_MIN, VOLUME_MAX)
	if value == sfx_volume:
		return
	sfx_volume = value
	_apply_bus(BUS_SFX, sfx_volume)
	save()


func set_fullscreen(on: bool) -> void:
	if on == fullscreen:
		return
	fullscreen = on
	_apply_window()
	save()


## 설정 파일에 쓴다. 실패하면 경고만 남기고 게임은 계속한다.
func save() -> bool:
	var config := ConfigFile.new()
	config.set_value(SECTION, "bgm_volume", bgm_volume)
	config.set_value(SECTION, "sfx_volume", sfx_volume)
	config.set_value(SECTION, "fullscreen", fullscreen)
	var error := config.save(settings_path)
	if error != OK:
		push_warning("설정을 저장하지 못했습니다 (%s): %s" % [settings_path, error_string(error)])
		return false
	return true


func _read_volume(config: ConfigFile, key: String) -> int:
	var value: Variant = config.get_value(SECTION, key, VOLUME_MAX)
	match typeof(value):
		TYPE_INT:
			return clampi(value, VOLUME_MIN, VOLUME_MAX)
		TYPE_FLOAT:
			if is_nan(value):
				return VOLUME_MAX
			return int(clampf(value, VOLUME_MIN, VOLUME_MAX))
	return VOLUME_MAX


func _apply_bus(bus_name: StringName, volume: int) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	if volume <= 0:
		AudioServer.set_bus_mute(index, true)
		return
	AudioServer.set_bus_mute(index, false)
	AudioServer.set_bus_volume_db(index, linear_to_db(volume / float(VOLUME_MAX)))


func _apply_window() -> void:
	# 화면이 없는 실행(헤드리스 테스트)에서는 창 모드를 바꾸지 않는다
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
