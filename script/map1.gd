extends Node2D

# 씬에 있는 포탈 노드 가져오기
# [중요] 씬 트리에서 포탈 이름이 'Portal' 이어야 합니다!
@onready var portal = $Portal 

func _process(_delta):
	# 1. 현재 맵에 살아있는 'enemy' 그룹의 숫자를 셉니다.
	var enemies = get_tree().get_nodes_in_group("enemy")
	var enemy_count = enemies.size()
	
	# [디버깅용] 남은 몬스터 수 확인 (너무 자주 뜨면 주석 처리하세요)
	# print("남은 몬스터: ", enemy_count)
	
	# 2. 몬스터가 한 마리도 없고(0), 포탈이 아직 닫혀있다면?
	if enemy_count == 0 and portal.is_open == false:
		print("모든 몬스터 처치 완료! 포탈 개방.")
		# 포탈을 엽니다!
		portal.open_portal()
