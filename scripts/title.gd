extends ParallaxBackground

@export var scene_music: AudioStream
@export var ui_fade_in_duration: float = 0.8
# 제작진 버튼을 누르면 이동할 스탭롤 씬 (uid로 지정해 파일명 이슈 회피)
@export_file("*.tscn") var credits_scene_path: String = "uid://m31j7l2xl3ih"

@onready var title_label: Label = $ParallaxLayer/Label
@onready var start_button: Button = $ParallaxLayer/Button
@onready var credits_button: Button = $ParallaxLayer/Button2

func _ready() -> void:
    # 이미 다른 씬에서 재생 중인 BGM이 있으면 유지
    if scene_music and not SoundManager.bgm_player.playing:
        SoundManager.play_music(scene_music)

    _set_ui_alpha(0.0)
    var tween := create_tween()
    tween.tween_property(title_label, "modulate:a", 1.0, ui_fade_in_duration)
    tween.parallel().tween_property(start_button, "modulate:a", 1.0, ui_fade_in_duration)
    tween.parallel().tween_property(credits_button, "modulate:a", 1.0, ui_fade_in_duration)

    # 제작진 버튼 → 스탭롤 씬으로 전환
    credits_button.pressed.connect(_on_credits_button_pressed)

func _on_credits_button_pressed() -> void:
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
