extends Area2D

@export var speed: float = 200.0 # 총알 속도
@export var damage: int = 1      # 데미지

var direction: Vector2 = Vector2.ZERO

func _ready():
	# 화면 밖으로 나가면 사라지는 신호 연결
	var notifier = $VisibleOnScreenNotifier2D
	notifier.screen_exited.connect(_on_screen_exited)
	
	# 무언가에 부딪혔을 때 신호 연결
	body_entered.connect(_on_body_entered)

func _process(delta):
	# 설정된 방향으로 계속 날아감
	position += direction * speed * delta

# [중요] 몬스터가 이 함수를 호출해서 "어느 방향으로 날아갈지" 알려줌
func setup(_direction):
	direction = _direction
	# 필요하다면 총알 회전 (진행 방향 보게 하기)
	rotation = direction.angle()

func _on_body_entered(body):
	# 1. 플레이어 맞춤
	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.take_damage(damage, global_position)
		queue_free() # 명중했으니 삭제
	
	# 2. [수정] 몬스터(적)끼리는 팀킬 방지 (부딪혀도 무시)
	# 이름에 "Monster"가 들어있거나, 같은 적 그룹이면 무시
	elif body.name.contains("Monster") or body.is_in_group("enemy"):
		return # 삭제 안 하고 그냥 지나감 (통과)
	
	# 3. 그 외 (벽, 바닥)에 닿으면 삭제
	else:
		queue_free()

func _on_screen_exited():
	queue_free() # 화면 밖으로 나가면 삭제
