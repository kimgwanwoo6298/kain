# BossHealthBar.gd
extends TextureProgressBar

# [중요] 이 줄이 있어야 인스펙터에 'Boss Node' 빈칸이 생깁니다!
@export var boss_node: Node2D 

func _ready():
	# 1. 인스펙터에서 보스를 직접 넣어줬는지 확인
	if boss_node:
		connect_boss_signals()
	else:
		# 2. 만약 안 넣어줬다면 'boss' 그룹을 가진 녀석을 스스로 찾음 (자동 연결)
		var bosses = get_tree().get_nodes_in_group("boss")
		if bosses.size() > 0:
			boss_node = bosses[0]
			connect_boss_signals()

func connect_boss_signals():
	# 보스의 최대 체력을 가져와서 내 최대치로 설정
	max_value = boss_node.max_hp
	# 현재 체력으로 설정
	value = boss_node.current_hp
	
	# 보스가 'health_changed' 신호를 보낼 때 update_bar 함수를 실행하도록 연결
	if not boss_node.health_changed.is_connected(update_bar):
		boss_node.health_changed.connect(update_bar)

# BossHealthBar.gd

# 기존 update_bar 함수를 지우고 이걸로 덮어씌우세요
func update_bar(current_hp, _max_hp):
	# [이전 방식] 즉시 변경 (뚝 끊김)
	# value = current_hp 
	
	# [새 방식] Tween을 사용해 부드럽게 변경 (0.4초 동안 스르륵)
	var tween = create_tween()
	tween.tween_property(self, "value", current_hp, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
