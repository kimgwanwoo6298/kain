# BossHealthBar.gd
extends ProgressBar

@export var boss_node: Node2D # 인스펙터에서 보스 노드를 끌어다 넣을 변수

func _ready():
	# 보스가 할당되지 않았을 경우를 대비한 안전장치
	if boss_node == null:
		# 만약 그룹으로 찾는다면 이렇게도 가능 (보스가 "boss" 그룹에 있다면)
		var bosses = get_tree().get_nodes_in_group("boss")
		if bosses.size() > 0:
			boss_node = bosses[0]
	
	if boss_node:
		# 보스의 체력 변경 신호와 내 함수를 연결
		boss_node.health_changed.connect(update_health_bar)
		
		# 초기값 설정
		max_value = boss_node.max_hp
		value = boss_node.max_hp
		
		# 처음에는 체력바 숨겼다가 보스전 시작하면 보이게 할 수도 있음
		# visible = false 

func update_health_bar(current_hp, max_hp):
	# 체력바 값 갱신
	value = current_hp
	max_value = max_hp # 혹시 최대 체력이 변할 경우를 대비
	
	# (선택 사항) 체력바가 보이게 하기
	# visible = true
