# Boss.gd (최종 AI - 이름 혼란 수정 / 타이머 버그 수정)
extends Node2D

# [★추가] "HP가 바뀌었다!"고 C님에게 알릴 신호
signal hp_changed(current_hp)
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

# --- [★이름 수정] 노드 바로가기 ---
@onready var animated_sprite = $AnimatedSprite2D
@onready var detection_range = $DetectionRange
@onready var ranged_attack_timer = $RangedAttackTimer
@onready var stance_timer = $StanceTimer
@onready var teleport_delay_timer = $TeleportDelayTimer
# (B님이 1단계에서 이름을 바꾼 '때리는' 노드)
@onready var melee_attack_box = $MeleeAttackBox 
# (B님이 '맞는' 노드를 Hitbox라고 만드셨기에, 그 이름을 사용합니다)
@onready var hitbox = $Hitbox 


# --- Godot 내장 함수 ---

func _ready():
	# (B님이 3개 타이머를 모두 만들었다고 가정)
	ranged_attack_timer.timeout.connect(_on_ranged_attack_timer_timeout)
	stance_timer.timeout.connect(_on_stance_timer_timeout)
	teleport_delay_timer.timeout.connect(_on_teleport_delay_timer_timeout)
	
	detection_range.body_entered.connect(_on_detection_range_body_entered)
	detection_range.body_exited.connect(_on_detection_range_body_exited)
	
	# [★이름 수정] B님의 'Hitbox' 노드에서 시그널을 연결합니다.
	# (B님이 Godot 에디터에서 'Hitbox' 노드의 area_entered를 이 함수에 연결해야 합니다!)
	# hitbox.area_entered.connect(_on_hitbox_area_entered) 
	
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


# --- 상태별 함수 ---
func chasing_state(_delta):
	global_position = global_position.move_toward(player_ref.global_position, speed * _delta)

func reposition_state(_delta):
	if player_ref == null: return
	var direction_to_player = global_position.direction_to(player_ref.global_position)
	global_position -= direction_to_player * reposition_speed * _delta


# --- 상태 변경 함수 (AI의 '뇌') ---
func change_state(new_state):
	if (current_state == State.DIE and new_state != State.DIE) or current_state == new_state:
		return
	
	match current_state:
		State.TELEPORT_ATTACK:
			$MeleeAttackBox/CollisionShape2D.disabled = true # [★이름 수정]
		State.DEFEND:
			$MeleeAttackBox/CollisionShape2D.disabled = true # [★이름 수정]
		State.REPOSITION:
			teleport_delay_timer.stop()

	current_state = new_state
	
	match new_state:
		State.IDLE:
			animated_sprite.play("idle")
			ranged_attack_timer.stop()
			stance_timer.stop()
		State.CHASING:
			animated_sprite.play("idle") # ('walk' 애니메이션)
			# [★핵심 버그 수정]
			# '추적' 상태가 타이머를 '재시작'하지 않습니다.
			# 타이머는 '플레이어 감지' 때만 켭니다.
			
		State.RANGED_ATTACK:
			spawn_projectile()
			teleport_delay_timer.start()
		State.TELEPORT_IN:
			# '암살' 시작! 모든 '견제' 타이머 강제 중지
			ranged_attack_timer.stop()
			stance_timer.stop()
			animated_sprite.play("teleport")
			teleport_delay_timer.start()
		State.TELEPORT_ATTACK:
			var player_facing = 1.0
			if player_ref.get_node("AnimatedSprite2D").flip_h == true:
				player_facing = -1.0
			global_position = player_ref.global_position + (Vector2.RIGHT * player_facing * 60.0)
			
			if player_ref.global_position.x < global_position.x:
				animated_sprite.flip_h = true
			else:
				animated_sprite.flip_h = false
			
			animated_sprite.play("attack_melee")
			$MeleeAttackBox/CollisionShape2D.disabled = false # [★이름 수정]
		State.DEFEND:
			animated_sprite.play("attack_melee")
			$MeleeAttackBox/CollisionShape2D.disabled = false # [★이름 수정]
		State.REPOSITION:
			animated_sprite.play("idle") # ('walk' 애니메이션)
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


# --- 발사체 생성 함수 ---
func spawn_projectile():
	if player_ref == null: return
	var projectile = BOSS_PROJECTILE.instantiate()
	if projectile == null:
		print("ERROR: 발사체 씬(BOSS_PROJECTILE) 경로가 잘못되었습니다!")
		return
	var direction = Vector2.RIGHT 
	var spawn_offset = Vector2(60, 0)
	if animated_sprite.flip_h == true:
		direction = Vector2.LEFT
		spawn_offset = Vector2(-60, 0) 
	var spawn_position = global_position + spawn_offset
	projectile.setup(spawn_position, direction) 
	get_parent().add_child(projectile)
	print("Fire Ranged Attack! (Soul Scythe)")


# --- ★★★ 핵심 AI 로직 (시그널) ★★★ ---

# [시그널 1] 2초마다 원거리 견제
func _on_ranged_attack_timer_timeout():
	if current_state == State.CHASING:
		change_state(State.RANGED_ATTACK)
		ranged_attack_timer.start() # 2초 타이머 '재시작'

# [시그널 2] 5초마다 암살 패턴 시작
func _on_stance_timer_timeout():
	# [★핵심 버그 수정]
	# '추적' 중이거나, '원거리 공격' 중이라도 5초가 되면 '암살'이 덮어쓴다!
	if current_state == State.CHASING or current_state == State.RANGED_ATTACK:
		change_state(State.TELEPORT_IN) # 암살 시작!

# [시그널 3] 0.5초 딜레이 타이머 (다용도)
func _on_teleport_delay_timer_timeout():
	if current_state == State.TELEPORT_IN:
		change_state(State.TELEPORT_ATTACK) # 2. 암살 - 나타나 공격!
	elif current_state == State.RANGED_ATTACK:
		change_state(State.CHASING) # 1. 원거리 공격 후 '추적' 복귀
	elif current_state == State.REPOSITION:
		# [★핵심 버그 수정] 콤보 끝! '추적' 복귀 및 '모든' 타이머 재시작!
		change_state(State.CHASING)
		ranged_attack_timer.start()
		stance_timer.start()

# [시그널 4] 애니메이션이 끝났을 때
func _on_animated_sprite_animation_finished():
	var current_anim = animated_sprite.animation
	
	if current_anim == "attack_melee":
		if current_state == State.TELEPORT_ATTACK:
			change_state(State.DEFEND)
		elif current_state == State.DEFEND:
			change_state(State.REPOSITION) # [★핵심] 방어기 -> 회피
			
	elif current_anim == "teleport":
		pass
	elif current_anim == "hit":
		change_state(State.CHASING)
	elif current_anim == "die":
		queue_free()


# --- (Area2D 시그널 함수들) ---
func _on_detection_range_body_entered(body):
	if body.is_in_group("player"):
		player_ref = body
		# [★핵심 버그 수정] 플레이어 발견! '추적' 시작 및 모든 타이머 '시작'
		change_state(State.CHASING)
		ranged_attack_timer.start()
		stance_timer.start()

func _on_detection_range_body_exited(body):
	if body == player_ref:
		player_ref = null
		change_state(State.IDLE)


# --- [★이름 수정] 피격/죽음 함수 ---
func take_damage(amount):
	if current_state == State.DIE or current_state == State.HIT:
		return
	hp -= amount
	print("Boss HP: ", hp)

	# [★추가] HP가 깎일 때마다 C님에게 신호를 보냄
	hp_changed.emit(hp)

	if hp <= 0:
		change_state(State.DIE)
	else:
		change_state(State.HIT)

# [★이름 수정]
# B님이 'Hitbox' 노드의 'area_entered' 시그널을 이 함수에 '직접' 연결해야 합니다!
func _on_hitbox_area_entered(area):
	# (A님과 'player_hitbox'로 그룹 이름을 통일했다고 가정)
	if area.is_in_group("player_hitbox"):
		take_damage(1)


# [★추가] 보스의 근접 공격이 A님과 닿았을 때
func _on_melee_attack_box_body_entered(body):
	if body.is_in_group("player"):
		# A님이 만든 'take_damage' 함수를 호출
		body.take_damage(1)
	pass # Replace with function body.
