extends Control

@onready var anim_player = $AnimationPlayer

func _ready():
	# 씬이 켜지자마자 'scroll' 애니메이션 재생
	anim_player.play("scroll")

# 애니메이션이 다 끝나면 자동으로 호출될 함수
func _on_animation_player_animation_finished(anim_name):
	if anim_name == "scroll":
		# 메인 화면(StartScreen)으로 이동 (파일 경로 꼭 확인하세요!)
		get_tree().change_scene_to_file("res://scenes/start_screen.tscn")

func _process(delta):
	# (선택사항) 플레이어가 지루해서 스페이스바를 누르면 바로 스킵
	if Input.is_action_just_pressed("ui_accept"):
		get_tree().change_scene_to_file("res://scenes/start_screen.tscn")
