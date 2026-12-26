extends ParallaxBackground

@export var scene_music: AudioStream
@export var ui_fade_in_duration: float = 0.8
# 제작진 버튼을 누르면 이동할 스탭롤 씬 (uid로 지정해 파일명 이슈 회피)
@export_file("*.tscn") var credits_scene_path: String = "uid://m31j7l2xl3ih"

@onready var title_label: Label = $ParallaxLayer/Label
@onready var start_button: Button = $ParallaxLayer/Button
@onready var credits_button: Button = $ParallaxLayer/Button2
@onready var continue_button: Button = $ParallaxLayer/ContinueButton
@onready var settings_button: Button = $ParallaxLayer/SettingsButton

func _ready() -> void:
    # 타이틀에서는 일시정지 메뉴를 열지 않는다 (#79)
    SaveManager.clear_checkpoint()
    # 대사 기록과 스킵·자동은 타이틀로 오면 비운다 (#115)
    DialogueControl.reset()
    # play_music 은 같은 곡이 나오는 중이면 다시 시작하지 않는다 (프롤로그·제작진 → 타이틀은 끊기지 않음)
    if scene_music:
        SoundManager.play_music(scene_music)

    _set_ui_alpha(0.0)
    var tween := create_tween()
    tween.tween_property(title_label, "modulate:a", 1.0, ui_fade_in_duration)
    tween.parallel().tween_property(start_button, "modulate:a", 1.0, ui_fade_in_duration)
    tween.parallel().tween_property(credits_button, "modulate:a", 1.0, ui_fade_in_duration)
    tween.parallel().tween_property(continue_button, "modulate:a", 1.0, ui_fade_in_duration)
    tween.parallel().tween_property(settings_button, "modulate:a", 1.0, ui_fade_in_duration)

    # 이어하기: 저장이 하나라도 있어야 켜진다. 저장 칸 화면에서 불러올 칸을 고른다 (#79)
    continue_button.disabled = not SaveManager.has_any_save()
    continue_button.pressed.connect(_on_continue_button_pressed)

    # 설정 버튼 → 설정 화면 (#114)
    settings_button.pressed.connect(_on_settings_button_pressed)

    # 제작진 버튼 → 스탭롤 씬으로 전환
    credits_button.pressed.connect(_on_credits_button_pressed)

func _on_continue_button_pressed() -> void:
    # 타이틀을 떠나는 중(게임 시작·제작진을 누른 뒤)이거나 확인 창·저장 칸 화면이 떠 있으면 동작하지 않는다 (#79)
    if start_button.disabled or credits_button.disabled or PauseMenu.is_open() or PauseMenu.confirm_dialog.is_asking():
        return
    await PauseMenu.open_slots_from_title()
    # 불러오지 않고 돌아왔으면 저장 상태가 바뀌었을 수 있으니 다시 본다
    if is_instance_valid(continue_button) and continue_button.is_inside_tree():
        continue_button.disabled = not SaveManager.has_any_save()
        continue_button.grab_focus()

func _on_settings_button_pressed() -> void:
    # 이어하기와 같은 조건: 타이틀을 떠나는 중이거나 다른 화면이 떠 있으면 동작하지 않는다 (#114)
    if start_button.disabled or credits_button.disabled or PauseMenu.is_open() or PauseMenu.confirm_dialog.is_asking():
        return
    await PauseMenu.open_settings_from_title()
    if is_instance_valid(settings_button) and settings_button.is_inside_tree():
        settings_button.grab_focus()

func _on_credits_button_pressed() -> void:
    # 저장 칸 화면·확인 창이 떠 있는 동안에는 뒤의 버튼을 누를 수 없다 (#79)
    if PauseMenu.is_open() or PauseMenu.confirm_dialog.is_asking():
        return
    # 중복 클릭 방지 후 스탭롤 씬으로 이동
    credits_button.disabled = true
    if credits_scene_path != "":
        get_tree().change_scene_to_file(credits_scene_path)
    else:
        push_error("Credits Scene Path가 지정되지 않았습니다.")
        credits_button.disabled = false

func _set_ui_alpha(alpha: float) -> void:
    if title_label:
        title_label.modulate.a = alpha
    if start_button:
        start_button.modulate.a = alpha
    if credits_button:
        credits_button.modulate.a = alpha
    if continue_button:
        continue_button.modulate.a = alpha
    if settings_button:
        settings_button.modulate.a = alpha
