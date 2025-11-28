extends CharacterBody2D

# [경로 확인] 투사체 파일 경로가 맞는지 확인해주세요.
const PROJECTILE_SCENE = preload("res://scenes/entities/monster/monster_projectile.tscn")

@export var max_hp: int = 10
@export var contact_damage: int = 1 # 몸통 박치기 데미지
var current_hp: int = 10

@onready var animated_sprite = $AnimatedSprite2D
@onready var attack_timer = $AttackTimer
@onready var muzzle = $Muzzle 
@onready var hurtbox = $Hurtbox 


@export var attack_interval: float = 5.0

var player = null 

func _ready():
	current_hp = max_hp
	
	attack_timer.wait_time = attack_interval
	
	
	attack_timer.start()
	
	# =================================================================
	# [핵심 1] 유령 모드 (물리적 충돌 끄기)
	# =================================================================
	# 몬스터 몸체(Body)가 플레이어를 벽처럼 막지 않게 설정
	set_collision_mask_value(1, false) 
	set_collision_layer_value(1, false)

	# =================================================================
	# [핵심 2] 피격 센서 켜기 (공격은 맞아야 함)
	# =================================================================
	# Hurtbox는 플레이어의 칼(Hitbox)에 감지되어야 하므로 레이어를 켭니다.
	# (플레이어 공격이 1번 레이어를 감지한다고 가정)
	hurtbox.set_collision_layer_value(1, true) 
	
	# Hurtbox가 플레이어 몸에 닿는 걸 감지하기 위해 마스크도 켭니다.
	hurtbox.set_collision_mask_value(1, true)
	
	# -----------------------------------------------------------------

	# 접촉 데미지 신호 연결 (에디터 연결 없어도 작동하게 함)
	if not hurtbox.body_entered.is_connected(_on_hurtbox_body_entered):
		hurtbox.body_entered.connect(_on_hurtbox_body_entered)
	
	# 공격 타이머 시작 (2초마다)
	attack_timer.wait_time = 2.0
	attack_timer.start()
	if not attack_timer.timeout.is_connected(_on_attack_timer_timeout):
		attack_timer.timeout.connect(_on_attack_timer_timeout)
	
	# 플레이어 찾기 (그룹으로)
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		player = players[0]
	else:
		print("!!! 경고: 'player' 그룹을 못 찾았습니다. player.tscn에서 그룹을 확인하세요.")

func _physics_process(_delta):
	# 중력 없음 (공중 고정)
	move_and_slide() 
	
	# 플레이어 바라보기 (방향 맞추기)
	if player:
		if player.global_position.x < global_position.x:
			# 플레이어가 왼쪽에 있을 때
			animated_sprite.flip_h = true
		else:
			# 플레이어가 오른쪽에 있을 때
			animated_sprite.flip_h = false

func _on_attack_timer_timeout():
	if player == null: return
	shoot()

func shoot():
	if PROJECTILE_SCENE == null: return
	
	var projectile = PROJECTILE_SCENE.instantiate()
	get_parent().add_child(projectile)
	projectile.global_position = muzzle.global_position
	
	# 플레이어 방향으로 발사
	var direction = (player.global_position - global_position).normalized()
	if projectile.has_method("setup"):
		projectile.setup(direction)

# [핵심 3] 플레이어가 몸에 닿았을 때 (접촉 데미지)
func _on_hurtbox_body_entered(body):
	# 상대가 플레이어인지 확인
	if body.is_in_group("player"):
		print("플레이어 접촉! 데미지 가함")
		if body.has_method("take_damage"):
			body.take_damage(contact_damage, global_position)

# [핵심 4] 플레이어에게 맞았을 때 (피격)
func take_damage(amount):
	current_hp -= amount
	print("몬스터 피격! 남은 체력: ", current_hp)
	
	# 빨갛게 깜빡이는 연출
	var tween = create_tween()
	tween.tween_property(animated_sprite, "modulate", Color.RED, 0.1)
	tween.tween_property(animated_sprite, "modulate", Color.WHITE, 0.1)
	
	if current_hp <= 0:
		die()

func die():
	print("몬스터 사망")
	# 폭발 이펙트 등을 넣고 싶으면 여기에 추가
	queue_free()
