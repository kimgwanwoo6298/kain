extends Control

# [중요] 여기에 연결할 씬 파일 경로를 적어주세요!
# 팀원에게 "게임 시작 씬"과 "타이틀 씬" 파일 위치가 어디냐고 물어보고 수정하면 됩니다.
# 지금은 예시 경로입니다. 본인 프로젝트에 맞게 경로를 꼭 확인하세요!
@export var game_scene_path: String = "res://scenes/levels/TestMap.tscn" 
@export var title_scene_path: String = "res://scenes/ui/TitleScreen.tscn"

func _ready():
	# 게임 오버 되면 마우스 커서가 보여야 버튼을 누르겠죠?
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

# 다시 하기 버튼 눌렀을 때
func _on_restart_button_pressed():
	if game_scene_path == "":
		print("오류: 이동할 게임 씬 경로가 비어있습니다!")
		return
	# 게임 맵으로 이동
	get_tree().change_scene_to_file(game_scene_path)

# 나가기 버튼 눌렀을 때
func _on_quit_button_pressed():
	# 만약 타이틀 화면이 아직 없다면, 일단 게임을 끄게 만듭니다.
	if title_scene_path == "":
		get_tree().quit()
	else:
		get_tree().change_scene_to_file(title_scene_path)
