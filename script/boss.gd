extends Node2D

const BOSS_PROJECTILE = preload("res://scenes/entities/boss/boss_projectile.tscn")

signal health_changed(current_value, max_value)

enum State {
	IDLE, CHASING, RANGED_ATTACK, TELEPORT_IN, TELEPORT_ATTACK, DEFEND, REPOSITION,
	HIT, DIE
}

@export var speed: float = 50.0
@export var reposition_speed: float = 150.0 
@export var max_hp: int = 50
@export var max_poise: int = 3
@export var min_distance: float = 60.0 

var current_hp: int = 0
var current_poise: int = 0
var current_state = State.IDLE
var player_ref = null

var is_phase_2: bool = false

@onready var melee_attack_box = $MeleeAttackBox
@onready var hitbox = $Hitbox
@onready var animated_sprite = $AnimatedSprite2D
@onready var detection_range = $DetectionRange
@onready var ranged_attack_timer = $RangedAttackTimer
@onready var stance_timer = $StanceTimer
@onready var teleport_delay_timer = $TeleportDelayTimer

func _ready():
	current_hp = max_hp
	current_poise = max_poise
	
	ranged_attack_timer.timeout.connect(_on_ranged_attack_timer_timeout)
	stance_timer.timeout.connect(_on_stance_timer_timeout)
	teleport_delay_timer.timeout.connect(_on_teleport_delay_timer_timeout)
	detection_range.body_entered.connect(_on_detection_range_body_entered)
	detection_range.body_exited.connect(_on_detection_range_body_exited)
	
	hitbox.collision_mask = hitbox.collision_mask | 1
	if not hitbox.body_entered.is_connected(_on_hitbox_body_entered):
		hitbox.body_entered.connect(_on_hitbox_body_entered)
	
	if not melee_attack_box.body_entered.is_connected(_on_melee_attack_box_body_entered):
		melee_attack_box.body_entered.connect(_on_melee_attack_box_body_entered)
		
	animated_sprite.animation_finished.connect(_on_animated_sprite_animation_finished)
	animated_sprite.play("idle")

func _process(_delta):
	if current_state == State.DIE: return
		
	if player_ref != null:
		if current_state == State.CHASING or current_state == State.REPOSITION or current_state == State.DEFEND:
			if player_ref.global_position.x < global_position.x:
				animated_sprite.flip_h = true
				melee_attack_box.position.x = -abs(melee_attack_box.position.x)
			else:
				animated_sprite.flip_h = false
				melee_attack_box.position.x = abs(melee_attack_box.position.x)

	match current_state:
		State.IDLE: pass
		State.CHASING: chasing_state(_delta)
		State.RANGED_ATTACK: pass
		State.TELEPORT_IN: pass
		State.TELEPORT_ATTACK: pass
		State.DEFEND: pass
		State.REPOSITION: reposition_state(_delta)
		State.HIT: pass
		State.DIE: pass

func chasing_state(_delta):
	if player_ref == null:
		change_state(State.IDLE)
		return
	
	var distance = global_position.distance_to(player_ref.global_position)
	
	if distance < min_distance:
		change_state(State.REPOSITION)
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
			$MeleeAttackBox/CollisionShape2D.set_deferred("disabled", true)
		State.DEFEND:
			$MeleeAttackBox/CollisionShape2D.set_deferred("disabled", true)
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
			if player_ref != null:
				if ranged_attack_timer.is_stopped(): ranged_attack_timer.start()
				if stance_timer.is_stopped(): stance_timer.start()
		State.RANGED_ATTACK:
			# [★수정] 기본 원거리 공격 시 3발 연속 발사
			spawn_projectile(3)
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
			$MeleeAttackBox/CollisionShape2D.set_deferred("disabled", false)
		State.DEFEND:
			animated_sprite.play("attack_melee")
			$MeleeAttackBox/CollisionShape2D.set_deferred("disabled", false)
		State.REPOSITION:
			animated_sprite.play("idle")
			# [★추가] 뒤로 빠질 때 견제용으로 1발 발사
			spawn_projectile(1)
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
			hitbox.set_deferred("monitorable", false)

# [★수정] 투사체 개수(count)를 입력받아 연속 발사하는 기능 추가
func spawn_projectile(count: int = 1):
	# count 횟수만큼 반복
	for i in range(count):
		# 쏘는 도중 죽거나 플레이어가 사라지면 중단
		if player_ref == null or current_state == State.DIE: return
		
		var projectile = BOSS_PROJECTILE.instantiate()
		if projectile == null: return
		
		var spawn_offset = Vector2(60, 0)
		if animated_sprite.flip_h == true:
			spawn_offset = Vector2(-60, 0)
		
		var spawn_position = global_position + spawn_offset
		var direction = spawn_position.direction_to(player_ref.global_position)
		
		projectile.setup(spawn_position, direction)
		projectile.rotation = direction.angle()
		
		get_parent().add_child(projectile)
		
		# [★추가] 1발 이상 쏠 때는 다음 발사까지 0.2초 대기 (다다당 효과)
		if count > 1:
			await get_tree().create_timer(0.2).timeout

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
		if ranged_attack_timer.is_stopped(): ranged_attack_timer.start()
		if stance_timer.is_stopped(): stance_timer.start()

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
		print("보스 사망! 엔딩 시퀀스 시작")
		
		# 1. 보스 모습 숨기기
		visible = false 
		
		# 2. 보스 로직 완전히 멈추기 (중요!)
		set_process(false) 
		set_physics_process(false)
		
		# 3. 3초 대기 (비장미)
		await get_tree().create_timer(3.0).timeout
		
		# 4. 엔딩 크레딧 씬으로 이동!
		# [주의] 경로가 본인 프로젝트 파일명과 정확히 일치해야 합니다!
		get_tree().change_scene_to_file("res://scenes/ending_credit.tscn")
		
		# 5. 삭제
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

func take_damage(amount, _source_pos = null):
	if current_state == State.DIE: return
	
	current_hp -= amount
	health_changed.emit(current_hp, max_hp)
	
	if current_hp <= float(max_hp) * 0.3 and not is_phase_2:
		start_phase_2()

	if current_hp <= 0:
		change_state(State.DIE)
		return

	current_poise -= 1
	if current_poise <= 0:
		change_state(State.HIT)
		current_poise = max_poise
	else:
		var tween = create_tween()
		tween.tween_property(animated_sprite, "modulate", Color(3, 0.5, 0.5), 0.1)
		tween.tween_property(animated_sprite, "modulate", Color.WHITE, 0.1)

func start_phase_2():
	is_phase_2 = true
	print(">>> 2페이즈 시작! 보스 광폭화! (체력 회복) <<<")
	
	current_hp = max_hp
	health_changed.emit(current_hp, max_hp)
	
	modulate = Color(1, 0.6, 0.6)
	
	speed *= 1.8
	reposition_speed *= 1.8
	
	ranged_attack_timer.wait_time *= 0.8
	stance_timer.wait_time *= 0.3
	
	if not ranged_attack_timer.is_stopped(): ranged_attack_timer.start()
	if not stance_timer.is_stopped(): stance_timer.start()

func _on_hitbox_body_entered(body):
	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.take_damage(1, global_position, false)

func _on_melee_attack_box_body_entered(body):
	print("근접 공격 범위 감지: ", body.name)
	
	if body.is_in_group("player"):
		print(" >> 플레이어 맞음! 데미지 1 적용")
		if body.has_method("take_damage"):
			body.take_damage(1, global_position)
		else:
			print(" >> 오류: 플레이어에게 take_damage 함수가 없음")

func _on_hitbox_area_entered(_area):
	pass
