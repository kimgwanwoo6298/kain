# Boss.gd (최종본: 슈퍼아머 + 체력바 + 패턴 재시작 기능 통합)
extends Node2D

const BOSS_PROJECTILE = preload("res://scenes/entities/boss/boss_projectile.tscn")

# UI에 체력 변경을 알리는 신호
signal health_changed(current_value, max_value)

enum State {
	IDLE, CHASING, RANGED_ATTACK, TELEPORT_IN, TELEPORT_ATTACK, DEFEND, REPOSITION,
	HIT, DIE
}

@export var speed: float = 50.0
@export var reposition_speed: float = 80.0

# [체력 설정]
@export var max_hp: int = 50 
var current_hp: int = 0

# [★추가] 슈퍼아머 설정 (몇 대 맞아야 경직되는지)
@export var max_poise: int = 3 
var current_poise: int = 0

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
	# 체력 및 슈퍼아머 초기화
	current_hp = max_hp
	current_poise = max_poise
	
	ranged_attack_timer.timeout.connect(_on_ranged_attack_timer_timeout)
	stance_timer.timeout.connect(_on_stance_timer_timeout)
	teleport_delay_timer.timeout.connect(_on_teleport_delay_timer_timeout)
	detection_range.body_entered.connect(_on_detection_range_body_entered)
	detection_range.body_exited.connect(_on_detection_range_body_exited)
	
	# 충돌 마스크 설정 및 신호 연결
	hitbox.collision_mask = hitbox.collision_mask | 1 
	if not hitbox.body_entered.is_connected(_on_hitbox_body_entered):
		hitbox.body_entered.connect(_on_hitbox_body_entered)
	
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
		State.TELEPORT_ATTACK: $MeleeAttackBox/CollisionShape2D.disabled = true 
		State.DEFEND: $MeleeAttackBox/CollisionShape2D.disabled = true 
		State.REPOSITION: teleport_delay_timer.stop()

	current_state = new_state
	
	match new_state:
		State.IDLE:
			animated_sprite.play("idle")
			ranged_attack_timer.stop()
			stance_timer.stop()
			
		State.CHASING:
			animated_sprite.play("idle")
			# [중요] 상태 복귀 시 꺼진 타이머 다시 켜기
			if player_ref != null:
				if ranged_attack_timer.is_stopped(): ranged_attack_timer.start()
				if stance_timer.is_stopped(): stance_timer.start()
					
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
			# 맞을 때는 패턴 타이머 일시 정지
			ranged_attack_timer.stop()
			stance_timer.stop()
			teleport_delay_timer.stop()
		State.DIE:
			animated_sprite.play("die")
			ranged_attack_timer.stop()
			stance_timer.stop()
			teleport_delay_timer.stop()
			hitbox.set_deferred("monitorable", false)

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
		# 님 코드는 _process를 쓰고 있어서 이게 꼭 필요합니다.
		set_process(false) 
		set_physics_process(false)
		
		# 3. 3초 대기 (비장미)
		await get_tree().create_timer(3.0).timeout
		
		# 4. 엔딩 크레딧 씬으로 이동!
		# [주의] 경로 오타 없는지 꼭 확인하세요! (대소문자 구분)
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

# [★수정] 슈퍼아머 로직이 적용된 take_damage
func take_damage(amount, _source_pos = null):
	if current_state == State.DIE: return
	
	# 1. 체력 감소 및 UI 갱신
	current_hp -= amount
	health_changed.emit(current_hp, max_hp)
	
	# 2. 사망 처리
	if current_hp <= 0:
		change_state(State.DIE)
		return

	# 3. 슈퍼아머(Poise) 체크
	current_poise -= 1
	
	if current_poise <= 0:
		# 저항력이 다 깎이면 비로소 경직(HIT) 발생
		print("보스 경직 발생!")
		change_state(State.HIT)
		current_poise = max_poise # 저항력 리필
	else:
		# 아직 버틸 수 있으면 빨갛게 번쩍이기만 함 (행동 유지)
		print("보스 슈퍼아머! 남은 저항력: ", current_poise)
		var tween = create_tween()
		# 강렬한 빨간색(R:3)으로 번쩍임
		tween.tween_property(animated_sprite, "modulate", Color(3, 0.5, 0.5), 0.1)
		tween.tween_property(animated_sprite, "modulate", Color.WHITE, 0.1)

func _on_hitbox_body_entered(body):
	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			# [중요] 몸통 박치기 시 플레이어가 넉백되지 않도록 false 전달
			body.take_damage(1, global_position, false) 

# Boss.gd 의 _on_melee_attack_box_body_entered 함수

func _on_melee_attack_box_body_entered(body):
	# [디버깅 1] 뭐라도 닿았는지 확인
	print("공격 범위에 닿은 물체: ", body.name) 
	
	if body.is_in_group("player"):
		# [디버깅 2] 플레이어 인식 성공
		print(" >> 플레이어 인식됨! 데미지 시도")
		
		if body.has_method("take_damage"):
			body.take_damage(1, global_position)
		else:
			print(" >> 주의: 플레이어에게 take_damage 함수가 없음")
# 에러 방지용 빈 함수
func _on_hitbox_area_entered(_area):
	pass
