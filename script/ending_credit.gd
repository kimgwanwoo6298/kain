extends Control

@onready var anim_player = $AnimationPlayer

func _ready():
	# 씬이 켜지자마자 'scroll' 애니메이션 재생
	anim_player.play("scroll")

# [★추가] 애니메이션 중간에 호출할 함수
# 이 함수가 실행되면 스크롤을 멈추고 5초 뒤에 타이틀로 갑니다.
func wait_and_go_to_title():
	# 1. 애니메이션(스크롤)을 그 자리에서 즉시 멈춤
	anim_player.pause()
	
	# 2. 5초 동안 기다림 (여운)
	await get_tree().create_timer(5.0).timeout
	
	# 3. 타이틀 화면으로 이동
	get_tree().change_scene_to_file("res://scenes/start_screen.tscn")

func _process(_delta):
	# 플레이어가 못 참고 스페이스바를 누르면 바로 스킵
	if Input.is_action_just_pressed("ui_accept"):
		get_tree().change_scene_to_file("res://scenes/start_screen.tscn")
