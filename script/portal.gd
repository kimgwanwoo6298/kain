extends Area2D

# [설정] 인스펙터에서 이미지를 넣을 수 있게 변수를 만듭니다.
@export var texture_inactive: Texture2D # 닫힌 포탈 (초록색)
@export var texture_active: Texture2D   # 열린 포탈 (검은색)
@export_file("*.tscn") var next_scene_path # 이동할 맵 파일

var is_open: bool = false # 포탈이 열렸는지 확인하는 변수

func _ready():
	# 게임 시작 시: 일단 '닫힌(초록색)' 상태로 시작
	$Sprite2D.texture = texture_inactive
	is_open = false

# [중요] 몬스터가 다 죽으면 이 함수를 호출해서 문을 열 겁니다!
func open_portal():
	is_open = true
	$Sprite2D.texture = texture_active # 검은색 이미지로 변경
	print("포탈이 열렸습니다!")

# 플레이어가 포탈에 닿았을 때
func _on_body_entered(body):
	# 플레이어이고 + 포탈이 열려있을(is_open == true) 때만 이동
	if body.is_in_group("player") and is_open:
		if next_scene_path:
			# 씬 이동 (안전하게 call_deferred 사용)
			call_deferred("change_scene")
		else:
			print("이동할 맵 경로가 설정되지 않았습니다!")

func change_scene():
	get_tree().change_scene_to_file(next_scene_path)
