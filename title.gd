extends ParallaxBackground

@export var scene_music: AudioStream
@export var ui_fade_in_duration: float = 0.8

@onready var title_label: Label = $ParallaxLayer/Label
@onready var start_button: Button = $ParallaxLayer/Button
@onready var quit_button: Button = $ParallaxLayer/Button2

func _ready() -> void:
    # 이미 다른 씬에서 재생 중인 BGM이 있으면 유지
    if scene_music and not SoundManager.bgm_player.playing:
        SoundManager.play_music(scene_music)

    _set_ui_alpha(0.0)
    var tween := create_tween()
    tween.tween_property(title_label, "modulate:a", 1.0, ui_fade_in_duration)
    tween.parallel().tween_property(start_button, "modulate:a", 1.0, ui_fade_in_duration)
    tween.parallel().tween_property(quit_button, "modulate:a", 1.0, ui_fade_in_duration)

func _set_ui_alpha(alpha: float) -> void:
    if title_label:
        title_label.modulate.a = alpha
    if start_button:
        start_button.modulate.a = alpha
    if quit_button:
        quit_button.modulate.a = alpha
