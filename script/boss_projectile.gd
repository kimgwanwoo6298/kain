# boss_projectile.gd (발사체 스크립트 최종본)
extends Area2D

var speed: float = 250.0 # 발사체 속도
var direction: Vector2 = Vector2.RIGHT # 날아갈 방향

# _ready: 씬이 시작될 때 '스스로' 시그널을 연결
func _ready():
	body_entered.connect(_on_body_entered)


# [★수정] 발사체가 A님과 닿았을 때
func _on_body_entered(body):
	if body.is_in_group("player"):
		# A님이 만든 'take_damage' 함수를 호출
		body.take_damage(1) 
		print("Player Hit by Projectile!")

	# 플레이어에 닿으면 즉시 사라짐 (벽에 닿게 하려면 수정 필요)
	queue_free()
	
	# 플레이어든 벽이든, 뭐든 닿으면 즉시 사라짐
	queue_free()


# 매 프레임 이동
func _process(delta):
	global_position += direction * speed * delta


# [★중요] boss.gd가 이 함수를 호출합니다
# "어디서, 어느 방향으로" 쏠지 설정하는 함수
func setup(_start_position, _direction):
	global_position = _start_position
	direction = _direction
	
	# 만약 왼쪽으로 쏜다면, 스프라이트도 뒤집기
	if direction == Vector2.LEFT:
		$AnimatedSprite2D.flip_h = true
