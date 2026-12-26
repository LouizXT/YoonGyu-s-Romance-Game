extends Control
## 설정 화면 (#114). 일시정지 메뉴와 타이틀의 "설정"이 함께 쓴다.
## 배경음악·효과음 음량(0~100, 5 단위)과 전체 화면. 바꾸는 즉시 Settings autoload 가 적용하고 저장한다.
## 이 화면은 값을 보여 주고 Settings 를 부르기만 한다. 언제 열고 닫을지는 부른 쪽(PauseMenu)이 정한다.
##
## 키보드: 위아래로 줄 이동(MenuFocus.ring), 슬라이더는 좌우, 전체 화면은 Enter.
## 테마의 포커스 모양이 비어 있어서, 포커스가 있는 줄의 이름 글씨를 분홍으로 바꿔 보여 준다.

## "돌아가기"를 눌렀을 때 낸다.
signal back_requested

const ACCENT: Color = Color(1, 0.7, 0.8, 1)
## 효과음 슬라이더를 바꿀 때 들려주는 소리의 선형 볼륨
const PREVIEW_VOLUME: float = 0.3

@onready var bgm_slider: HSlider = $Panel/Margin/VBox/BgmRow/Slider
@onready var bgm_value: Label = $Panel/Margin/VBox/BgmRow/Value
@onready var bgm_name: Label = $Panel/Margin/VBox/BgmRow/Name
@onready var sfx_slider: HSlider = $Panel/Margin/VBox/SfxRow/Slider
@onready var sfx_value: Label = $Panel/Margin/VBox/SfxRow/Value
@onready var sfx_name: Label = $Panel/Margin/VBox/SfxRow/Name
@onready var fullscreen_button: Button = $Panel/Margin/VBox/FullscreenRow/Toggle
@onready var fullscreen_name: Label = $Panel/Margin/VBox/FullscreenRow/Name
@onready var back_button: Button = $Panel/Margin/VBox/BackButton
@onready var preview: AudioStreamPlayer = $Preview


func _ready() -> void:
	visible = false
	bgm_slider.value_changed.connect(_on_bgm_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	fullscreen_button.pressed.connect(_on_fullscreen_pressed)
	back_button.pressed.connect(func(): back_requested.emit())
	_track_focus(bgm_slider, bgm_name)
	_track_focus(sfx_slider, sfx_name)
	_track_focus(fullscreen_button, fullscreen_name)
	preview.bus = "SFX"
	preview.volume_db = linear_to_db(PREVIEW_VOLUME)
	MenuFocus.ring([bgm_slider, sfx_slider, fullscreen_button, back_button])


## 설정 화면을 연다. 값을 채울 때는 소리를 내지 않는다.
func open() -> void:
	visible = true
	_refresh()
	bgm_slider.grab_focus()


func close() -> void:
	visible = false
	preview.stop()


func _refresh() -> void:
	bgm_slider.set_value_no_signal(Settings.bgm_volume)
	sfx_slider.set_value_no_signal(Settings.sfx_volume)
	bgm_value.text = str(Settings.bgm_volume)
	sfx_value.text = str(Settings.sfx_volume)
	_show_fullscreen()


func _show_fullscreen() -> void:
	fullscreen_button.text = "켬" if Settings.fullscreen else "끔"


func _on_bgm_changed(value: float) -> void:
	Settings.set_bgm_volume(int(value))
	bgm_value.text = str(Settings.bgm_volume)


func _on_sfx_changed(value: float) -> void:
	Settings.set_sfx_volume(int(value))
	sfx_value.text = str(Settings.sfx_volume)
	# 연달아 바꾸면 처음부터 다시 튼다. 일시정지 중에도 나오도록 SoundManager.play_sfx 가 아니라 이 화면의 재생기를 쓴다
	preview.play()


func _on_fullscreen_pressed() -> void:
	Settings.set_fullscreen(not Settings.fullscreen)
	_show_fullscreen()


func _track_focus(control: Control, name_label: Label) -> void:
	control.focus_entered.connect(func(): name_label.add_theme_color_override("font_color", ACCENT))
	control.focus_exited.connect(func(): name_label.remove_theme_color_override("font_color"))
