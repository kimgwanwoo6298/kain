extends Area2D # 또는 Node2D, CharacterBody2D (사용하시는 노드에 맞게)

@export var speed: float = 300.0
@export var lifetime: float = 3.0 # 3초 뒤에 사라짐

var direction: Vector2 = Vector2.RIGHT
var timer: float = 0.0

func _ready():
	# 혹시 모를 안전장치 (생성 후 일정 시간 뒤 자동 삭제)
	await get_tree().create_timer(lifetime).timeout
	queue_free()

func _process(delta):
	# [★핵심 수정] 
	# 기존: position.x += speed * delta (X축으로만 이동)
	# 변경: position += direction * speed * delta (받은 방향으로 이동)
	position += direction * speed * delta

# 보스 스크립트에서 호출하는 함수
func setup(pos: Vector2, dir: Vector2):
	position = pos
	direction = dir.normalized()
	
	# [옵션] 화살이나 미사일처럼 이미지가 회전해야 한다면 아래 주석 해제
	rotation = direction.angle()

# 플레이어와 부딪혔을 때 처리
func _on_body_entered(body):
	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.take_damage(1, global_position) # 투사체 위치 정보 전달 (넉백용)
			queue_free() # 맞았으니 투사체 삭제
	
	# 벽(Floor)에 부딪히면 삭제 (필요 시 주석 해제)
	# if body.is_in_group("floor"):
	# 	queue_free()

# (만약 Area2D라면 body_entered 시그널을 연결해야 합니다)
# 이 함수가 연결 안 되어 있다면 에디터에서 연결하거나 _ready에 연결 코드 추가 필요
