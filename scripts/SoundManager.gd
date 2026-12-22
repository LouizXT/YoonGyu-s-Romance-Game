extends Node

var bgm_player: AudioStreamPlayer
var fade_layer: CanvasLayer
var color_rect: ColorRect
## 다음 대사 씬을 대본의 이 제목부터 시작시킨다 (예: 10-2 → 10 의 "choices"). 한 번 쓰면 비운다.
var next_start_title: String = ""
var bgm_volume_tween: Tween
## change_scene_with_fade 의 진행 중인 페이드 (#79). 불러오기가 도중에 취소할 수 있게 보관한다.
var _fade_tween: Tween

## 배경음악 기본 볼륨 (선형). 씬 시작과 불러오기가 이 값으로 되돌린다.
const DEFAULT_BGM_VOLUME: float = 0.5
const SILENT_DB: float = -80.0
const SFX_TWEEN_META: StringName = &"sfx_tween"

func _ready():
	# 1. 배경음악 플레이어 설정
	bgm_player = AudioStreamPlayer.new()
	bgm_player.bus = "BGM" # default_bus_layout.tres 의 BGM 버스 (#87)
	bgm_player.volume_db = linear_to_db(DEFAULT_BGM_VOLUME) # 기본 볼륨 50%
	# 일시정지 메뉴(#79)가 열려 있어도 배경음악은 계속 흐른다. 볼륨 트윈은 SoundManager 에 묶여 있어 멈춘다.
	bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(bgm_player)
	bgm_player.finished.connect(bgm_player.play) # 무한 반복

	# 2. 화면 페이드용 레이어 설정
	fade_layer = CanvasLayer.new()
	fade_layer.layer = 128
	add_child(fade_layer)

	color_rect = ColorRect.new()
	color_rect.color = Color(0, 0, 0, 0) # 투명 시작
	color_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(color_rect)

# 배경음악 재생
func play_music(music_stream: AudioStream):
	if bgm_player.stream == music_stream and bgm_player.playing:
		return
	bgm_player.stream = music_stream
	bgm_player.play()

# 배경음악 볼륨 조절 (페이드 기능 포함)
# linear_to_db(0.0)은 -inf라서 트윈 중간값이 NaN이 된다. 무음은 -80dB로 대신한다.
func set_bgm_volume(linear_volume: float, duration: float = 0.0):
	var target_db = maxf(linear_to_db(linear_volume), SILENT_DB)

	# 이전 볼륨 트윈이 남아 있으면 멈춘다. (씬이 바뀌어도 살아 있어서 새 페이드를 덮어쓴다)
	if bgm_volume_tween and bgm_volume_tween.is_valid():
		bgm_volume_tween.kill()

	if duration > 0:
		bgm_volume_tween = create_tween()
		bgm_volume_tween.tween_property(bgm_player, "volume_db", target_db, duration)
	else:
		bgm_player.volume_db = target_db

# [수정됨] 효과음 재생 (볼륨 조절 기능 추가됨)
# volume 인자의 기본값은 0.2 (20%)입니다.
func play_sfx(sfx_stream: AudioStream, fade_time: float = 1.0, volume: float = 0.2):
	var sfx_player = AudioStreamPlayer.new()
	add_child(sfx_player)
	sfx_player.stream = sfx_stream
	sfx_player.bus = "SFX"
	
	# 시작은 무음
	sfx_player.volume_db = -80.0
	sfx_player.play()
	
	var tween = create_tween()
	# 전달받은 volume을 데시벨로 변환
	var target_db = linear_to_db(volume)
	
	# 소리 길이에 따른 페이드 시간 안전장치
	var duration = sfx_stream.get_length()
	var actual_fade = min(fade_time, duration / 2.5)
	
	# [페이드인]
	tween.tween_property(sfx_player, "volume_db", target_db, actual_fade)
	
	var stay_time = duration - (actual_fade * 2.0)
	if stay_time > 0:
		tween.tween_interval(stay_time)
		# [페이드아웃]
		tween.tween_property(sfx_player, "volume_db", -80.0, actual_fade)
	
	tween.finished.connect(sfx_player.queue_free)
	sfx_player.set_meta(SFX_TWEEN_META, tween) # fade_out_sfx()가 이 트윈을 멈출 수 있게 보관

# 재생 중인 효과음을 모두 서서히 줄이고 끝낸다 (예: 선택지에서 BGM과 함께 페이드아웃)
func fade_out_sfx(duration: float = 1.0):
	for child in get_children():
		if not (child is AudioStreamPlayer) or child == bgm_player or not child.has_meta(SFX_TWEEN_META):
			continue
		# play_sfx()의 페이드인·유지·페이드아웃 트윈을 멈추고, 지금 볼륨에서 무음까지 줄인다
		var old_tween: Tween = child.get_meta(SFX_TWEEN_META)
		if old_tween and old_tween.is_valid():
			old_tween.kill()
		var fade_tween := create_tween()
		fade_tween.tween_property(child, "volume_db", SILENT_DB, duration)
		fade_tween.finished.connect(child.queue_free)
		child.set_meta(SFX_TWEEN_META, fade_tween)

# 씬 전환 (페이드 효과)
# 페이드 아웃 → 씬 바꾸기 → 페이드 인을 트윈 하나로 이어, 불러오기가 cancel_scene_change() 로 통째로 멈출 수 있다. (#79)
func change_scene_with_fade(scene_path: String):
	if color_rect.color.a > 0:
		return

	# 페이드 아웃 (화면 어두워짐) → 씬 바꾸기 → 페이드 인 (화면 밝아짐)
	_fade_tween = create_tween()
	_fade_tween.tween_property(color_rect, "color:a", 1.0, 0.5)
	_fade_tween.tween_callback(func(): get_tree().change_scene_to_file(scene_path))
	_fade_tween.tween_property(color_rect, "color:a", 0.0, 0.5)

## 진행 중인 change_scene_with_fade 를 멈추고 화면을 밝힌다. 불러오기·타이틀로 가기 직전에 부른다. (#79)
## 이걸 안 부르면 옛 페이드가 나중에 옛 씬으로 바꾸거나 화면을 검게 남길 수 있다.
func cancel_scene_change() -> void:
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null
	color_rect.color.a = 0.0

## 씬 전환이 진행 중인가 (페이드로 화면이 어둡거나 페이드 트윈이 살아 있다).
func is_changing_scene() -> bool:
	return color_rect.color.a > 0.0 or (_fade_tween != null and _fade_tween.is_valid())

## 화면을 바로 검게 덮고 씬을 바꾼 뒤 서서히 밝힌다. 불러오기가 쓴다. (#79)
## 옛 씬이 페이드 아웃 0.5초 동안 계속 진행하다가 스스로 씬을 바꾸는 일이 없도록 페이드 아웃을 건너뛴다.
func change_scene_instant(scene_path: String) -> Error:
	cancel_scene_change()
	color_rect.color.a = 1.0
	var error := get_tree().change_scene_to_file(scene_path)
	_fade_tween = create_tween()
	_fade_tween.tween_property(color_rect, "color:a", 0.0, 0.5)
	return error

## 불러오기·타이틀로 가기에서 소리를 "자연스럽게 도착했을 때" 상태로 되돌린다. (#79)
## 남은 효과음을 모두 끄고, 볼륨 페이드를 멈춰 기본 볼륨으로 되돌리고(Scene 4 선택지는 볼륨을 0 으로 줄인다),
## music_path 가 있으면 그 음악을, 없으면 지금 음악을 멈춘다. 같은 음악이 이미 나오는 중이면 다시 시작하지 않는다.
func reset_audio(music_path: String = "") -> void:
	for child in get_children():
		if child is AudioStreamPlayer and child != bgm_player:
			if child.has_meta(SFX_TWEEN_META):
				var old_tween: Tween = child.get_meta(SFX_TWEEN_META)
				if old_tween and old_tween.is_valid():
					old_tween.kill()
			child.queue_free()
	set_bgm_volume(DEFAULT_BGM_VOLUME)
	var stream: AudioStream = null
	if music_path != "" and ResourceLoader.exists(music_path):
		stream = load(music_path) as AudioStream
	if stream:
		play_music(stream)
	else:
		bgm_player.stop()
		bgm_player.stream = null

## 지금 재생 중인 배경음악의 리소스 경로. 없으면 "".
func get_music_path() -> String:
	if bgm_player.stream and bgm_player.playing:
		return bgm_player.stream.resource_path
	return ""

# 대사 씬이 시작할 대본 제목을 돌려준다. next_start_title 이 있으면 그것을 쓰고 비운다.
func take_start_title(default_title: String) -> String:
	var title := next_start_title if next_start_title != "" else default_title
	next_start_title = ""
	return title
