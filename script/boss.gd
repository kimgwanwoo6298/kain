# Boss.gd (오류 수정 완료)
extends Node2D

const BOSS_PROJECTILE = preload("res://scenes/entities/boss/boss_projectile.tscn")

enum State {
	IDLE, CHASING, RANGED_ATTACK, TELEPORT_IN, TELEPORT_ATTACK, DEFEND, REPOSITION,
	HIT, DIE
}

@export var speed: float = 50.0
@export var reposition_speed: float = 80.0
@export var hp: int = 10

var current_state = State.IDLE
var player_ref = null

@onready var melee_attack_box = $MeleeAttackBox 
@onready var hitbox = $Hitbox 
@onready var animated_sprite = $AnimatedSprite2D
@onready var detection_range = $DetectionRange
@onready var ranged_attack_timer = $RangedAttackTimer
@onready var stance_timer = $StanceTimer
@onready var teleport_delay_timer = $TeleportDelayTimer

func _ready():
	ranged_attack_timer.timeout.connect(_on_ranged_attack_timer_timeout)
	stance_timer.timeout.connect(_on_stance_timer_timeout)
	teleport_delay_timer.timeout.connect(_on_teleport_delay_timer_timeout)
	detection_range.body_entered.connect(_on_detection_range_body_entered)
	detection_range.body_exited.connect(_on_detection_range_body_exited)
	
	# [중요] 보스 몸(Hitbox)이 플레이어의 '몸(Layer 1)'을 감지하도록 강제 설정
	hitbox.collision_mask = hitbox.collision_mask | 1 
	
	# [필수] 몸통 박치기 신호 연결 (이건 에디터에 연결 안 되어 있으므로 코드로 연결)
	if not hitbox.body_entered.is_connected(_on_hitbox_body_entered):
		hitbox.body_entered.connect(_on_hitbox_body_entered)
	
	# (삭제함) area_entered는 이미 에디터에서 연결되어 있어서 삭제했습니다.
	
	animated_sprite.animation_finished.connect(_on_animated_sprite_animation_finished)
	animated_sprite.play("idle")

func _process(_delta):
	if current_state == State.DIE: return
		
	if player_ref != null:
		if current_state == State.CHASING or current_state == State.REPOSITION or current_state == State.DEFEND:
			if player_ref.global_position.x < global_position.x:
				animated_sprite.flip_h = true
			else:
				animated_sprite.flip_h = false

	match current_state:
		State.IDLE:
			pass
		State.CHASING:
			chasing_state(_delta)
		State.RANGED_ATTACK:
			pass
		State.TELEPORT_IN:
			pass
		State.TELEPORT_ATTACK:
			pass
		State.DEFEND:
			pass
		State.REPOSITION:
			reposition_state(_delta)
		State.HIT:
			pass
		State.DIE:
			pass

func chasing_state(_delta):
	if player_ref == null:
		change_state(State.IDLE)
		return 
	global_position = global_position.move_toward(player_ref.global_position, speed * _delta)

func reposition_state(_delta):
	if player_ref == null: 
		change_state(State.IDLE)
		return
	var direction_to_player = global_position.direction_to(player_ref.global_position)
	global_position -= direction_to_player * reposition_speed * _delta

func change_state(new_state):
	if (current_state == State.DIE and new_state != State.DIE) or current_state == new_state:
		return
	
	match current_state:
		State.TELEPORT_ATTACK:
			$MeleeAttackBox/CollisionShape2D.disabled = true 
		State.DEFEND:
			$MeleeAttackBox/CollisionShape2D.disabled = true 
		State.REPOSITION:
			teleport_delay_timer.stop()

	current_state = new_state
	
	match new_state:
		State.IDLE:
			animated_sprite.play("idle")
			ranged_attack_timer.stop()
			stance_timer.stop()
		State.CHASING:
			animated_sprite.play("idle") 
		State.RANGED_ATTACK:
			spawn_projectile()
			teleport_delay_timer.start()
		State.TELEPORT_IN:
			ranged_attack_timer.stop()
			stance_timer.stop()
			animated_sprite.play("teleport")
			teleport_delay_timer.start()
		State.TELEPORT_ATTACK:
			if player_ref == null:
				change_state(State.IDLE)
				return
			var player_facing = 1.0
			if player_ref.get_node("AnimatedSprite2D").flip_h == true:
				player_facing = -1.0
			global_position = player_ref.global_position + (Vector2.RIGHT * player_facing * 60.0)
			
			if player_ref.global_position.x < global_position.x:
				animated_sprite.flip_h = true
			else:
				animated_sprite.flip_h = false
			
			animated_sprite.play("attack_melee")
			$MeleeAttackBox/CollisionShape2D.disabled = false 
		State.DEFEND:
			animated_sprite.play("attack_melee")
			$MeleeAttackBox/CollisionShape2D.disabled = false 
		State.REPOSITION:
			animated_sprite.play("idle")
			teleport_delay_timer.start()
		State.HIT:
			animated_sprite.play("hit")
			ranged_attack_timer.stop()
			stance_timer.stop()
			teleport_delay_timer.stop()
		State.DIE:
			animated_sprite.play("die")
			ranged_attack_timer.stop()
			stance_timer.stop()
			teleport_delay_timer.stop()

func spawn_projectile():
	if player_ref == null: return
	var projectile = BOSS_PROJECTILE.instantiate()
	if projectile == null: return
	var direction = Vector2.RIGHT 
	var spawn_offset = Vector2(60, 0)
	if animated_sprite.flip_h == true:
		direction = Vector2.LEFT
		spawn_offset = Vector2(-60, 0) 
	var spawn_position = global_position + spawn_offset
	projectile.setup(spawn_position, direction) 
	get_parent().add_child(projectile)

func _on_ranged_attack_timer_timeout():
	if current_state == State.CHASING:
		change_state(State.RANGED_ATTACK)
		ranged_attack_timer.start()

func _on_stance_timer_timeout():
	if current_state == State.CHASING or current_state == State.RANGED_ATTACK:
		change_state(State.TELEPORT_IN)

func _on_teleport_delay_timer_timeout():
	if current_state == State.TELEPORT_IN:
		change_state(State.TELEPORT_ATTACK)
	elif current_state == State.RANGED_ATTACK:
		change_state(State.CHASING)
	elif current_state == State.REPOSITION:
		change_state(State.CHASING)
		ranged_attack_timer.start()
		stance_timer.start()

func _on_animated_sprite_animation_finished():
	var current_anim = animated_sprite.animation
	if current_anim == "attack_melee":
		if current_state == State.TELEPORT_ATTACK:
			change_state(State.DEFEND)
		elif current_state == State.DEFEND:
			change_state(State.REPOSITION)
	elif current_anim == "hit":
		change_state(State.CHASING)
	elif current_anim == "die":
		queue_free()

func _on_detection_range_body_entered(body):
	if body.is_in_group("player"):
		player_ref = body
		change_state(State.CHASING)
		ranged_attack_timer.start()
		stance_timer.start()

func _on_detection_range_body_exited(body):
	if body == player_ref:
		player_ref = null
		change_state(State.IDLE)

func take_damage(amount):
	if current_state == State.DIE or current_state == State.HIT:
		return
	hp -= amount
	print("Boss HP: ", hp)
	if hp <= 0:
		change_state(State.DIE)
	else:
		change_state(State.HIT)

# [1] 보스가 플레이어의 '공격(Area)'을 맞았을 때 (데미지 처리 확인용)
func _on_hitbox_area_entered(area):
	if area.is_in_group("player_hitbox"):
		print("Boss hit by player attack!")
		# 보스가 맞아야 한다면 여기서 take_damage(1) 호출 (지금은 player.gd 수정 전이라 주석 처리 추천)
		# take_damage(1)

# [2] 보스 몸(Hitbox)에 플레이어 몸이 닿았을 때
func _on_hitbox_body_entered(body):
	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			print("Boss Body Hit Player!")
			# [★수정] global_position 추가 (플레이어가 보스 반대편으로 밀려나게 함)
			body.take_damage(1, global_position) 

# [3] 보스의 공격(MeleeAttackBox)이 닿았을 때
func _on_melee_attack_box_body_entered(body):
	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			# [★수정] global_position 추가
			body.take_damage(1, global_position)
