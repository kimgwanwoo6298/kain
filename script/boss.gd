# Boss.gd (최종 AI - 'animation_finished' 0-argument 버그 수정)
extends Node2D

const BOSS_PROJECTILE = preload("res://scenes/entities/boss/boss_projectile.tscn")

enum State {
	IDLE, CHASING, RANGED_ATTACK, TELEPORT_IN, TELEPORT_ATTACK, DEFEND, REPOSITION
}

@export var speed: float = 50.0
@export var reposition_speed: float = 80.0
var current_state = State.IDLE
var player_ref = null

@onready var animated_sprite = $AnimatedSprite2D
@onready var detection_range = $DetectionRange
@onready var melee_hitbox = $MeleeHitbox
@onready var ranged_attack_timer = $RangedAttackTimer
@onready var stance_timer = $StanceTimer
@onready var teleport_delay_timer = $TeleportDelayTimer

func _ready():
	ranged_attack_timer.timeout.connect(_on_ranged_attack_timer_timeout)
	stance_timer.timeout.connect(_on_stance_timer_timeout)
	teleport_delay_timer.timeout.connect(_on_teleport_delay_timer_timeout)
	detection_range.body_entered.connect(_on_detection_range_body_entered)
	detection_range.body_exited.connect(_on_detection_range_body_exited)
	
	# [★핵심] 시그널 연결을 '코드'로 하면 Godot 4.x가 자동으로 0-argument를 처리해 줍니다.
	animated_sprite.animation_finished.connect(_on_animated_sprite_animation_finished)
	
	animated_sprite.play("idle")

func _process(_delta):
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

func chasing_state(_delta):
	global_position = global_position.move_toward(player_ref.global_position, speed * _delta)

func reposition_state(_delta):
	if player_ref == null: return
	var direction_to_player = global_position.direction_to(player_ref.global_position)
	global_position -= direction_to_player * reposition_speed * _delta

func change_state(new_state):
	if current_state == new_state: return
	
	match current_state:
		State.TELEPORT_ATTACK:
			$MeleeHitbox/CollisionShape2D.disabled = true
		State.DEFEND:
			$MeleeHitbox/CollisionShape2D.disabled = true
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
			if ranged_attack_timer.is_stopped():
				ranged_attack_timer.start()
			if stance_timer.is_stopped():
				stance_timer.start()
		State.RANGED_ATTACK:
			spawn_projectile()
			teleport_delay_timer.start()
		State.TELEPORT_IN:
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
			$MeleeHitbox/CollisionShape2D.disabled = false
		State.DEFEND:
			animated_sprite.play("attack_melee")
			$MeleeHitbox/CollisionShape2D.disabled = false
		State.REPOSITION:
			animated_sprite.play("idle") # ('walk' 애니메이션)
			teleport_delay_timer.start()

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

func _on_ranged_attack_timer_timeout():
	if current_state == State.CHASING:
		change_state(State.RANGED_ATTACK)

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

# --- ★★★ 핵심 멈춤 버그 수정 ★★★ ---
# 'animation_finished' 시그널은 인자(argument)를 0개 보냅니다.
# 따라서 (anim_name) 인자를 '반드시' 제거해야 합니다.
func _on_animated_sprite_animation_finished():
	
	# 'anim_name' 변수 대신, '현재 재생 중인' 애니메이션 이름을 직접 확인합니다.
	var current_anim = animated_sprite.animation
	
	if current_anim == "attack_melee":
		if current_state == State.TELEPORT_ATTACK:
			change_state(State.DEFEND)
		elif current_state == State.DEFEND:
			change_state(State.REPOSITION)
			
	elif current_anim == "teleport":
		if current_state == State.TELEPORT_IN:
			pass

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
