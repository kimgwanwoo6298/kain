# Player.gd (짧고 강한 넉백 수정 완료)
extends CharacterBody2D

# --- 속도 설정 ---
@export var speed: float = 150.0
@export var jump_velocity: float = -400.0
@export var dash_speed: float = 300.0
@export var slide_speed: float = 350.0

# [★수정] 넉백 힘을 100 -> 350으로 대폭 올림 (걷는 속도보다 빨라야 d티가 남)
@export var knockback_force: float = 350.0 

@export var max_jumps: int = 2 
var jump_count: int = 0        

var gravity = ProjectSettings.get_setting("physics/2d/default_gravity")

enum State { IDLE, RUN, JUMP, ATTACK, HIT, DASH, SLIDE }
var current_state = State.IDLE

@onready var animated_sprite = $AnimatedSprite2D
@onready var hitbox = $Hitbox
@onready var hurtbox = $Hurtbox
@onready var i_frame_timer = $IFrameTimer

func _ready():
	i_frame_timer.connect("timeout", _on_i_frame_timer_timeout)
	animated_sprite.connect("animation_finished", _on_animated_sprite_2d_animation_finished)
	hitbox.monitoring = false 

func _physics_process(delta):
	# 중력 적용
	if not is_on_floor():
		velocity.y += gravity * delta

	if is_on_floor() and current_state != State.JUMP:
		jump_count = 0

	match current_state:
		State.IDLE: idle_state(delta)
		State.RUN: run_state(delta)
		State.JUMP: jump_state(delta)
		State.ATTACK: attack_state(delta)
		State.HIT: hit_state(delta)
		State.DASH: dash_state(delta)
		State.SLIDE: slide_state(delta)

	move_and_slide()

# --- 상태별 로직 ---

func idle_state(_delta):
	animated_sprite.play("idle")
	velocity.x = 0
	if Input.is_action_just_pressed("ui_jump"): change_state(State.JUMP)
	elif Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right"): change_state(State.RUN)
	elif Input.is_action_just_pressed("ui_attack"): change_state(State.ATTACK)

func run_state(_delta):
	animated_sprite.play("run")
	var direction = Input.get_axis("ui_left", "ui_right")
	if direction:
		velocity.x = direction * speed
		animated_sprite.flip_h = (direction < 0)
	else:
		velocity.x = 0
		change_state(State.IDLE)

	if Input.is_action_just_pressed("ui_down"): change_state(State.SLIDE); return
	if Input.is_action_pressed("ui_dash"): change_state(State.DASH)
	elif Input.is_action_just_pressed("ui_jump"): change_state(State.JUMP)
	elif Input.is_action_just_pressed("ui_attack"): change_state(State.ATTACK)

func jump_state(_delta):
	animated_sprite.play("jump")
	var direction = Input.get_axis("ui_left", "ui_right")
	if direction:
		velocity.x = direction * speed
		animated_sprite.flip_h = (direction < 0)
	else:
		velocity.x = 0

	if Input.is_action_just_pressed("ui_jump") and jump_count < max_jumps:
		velocity.y = jump_velocity
		jump_count += 1
		animated_sprite.frame = 0 
		animated_sprite.play("jump")

	if is_on_floor():
		if direction: change_state(State.RUN)
		else: change_state(State.IDLE)

func slide_state(_delta):
	animated_sprite.play("sliding")
	var direction = -1 if animated_sprite.flip_h else 1
	velocity.x = direction * slide_speed

func dash_state(_delta):
	animated_sprite.play("dash")
	var direction = Input.get_axis("ui_left", "ui_right")
	var dash_dir = direction
	if dash_dir == 0: dash_dir = -1 if animated_sprite.flip_h else 1
	velocity.x = dash_dir * dash_speed
	animated_sprite.flip_h = (dash_dir < 0)

	if Input.is_action_just_pressed("ui_down"): change_state(State.SLIDE); return
	if Input.is_action_just_pressed("ui_jump"): change_state(State.JUMP); return
	if not Input.is_action_pressed("ui_dash"): change_state(State.RUN)
	elif Input.is_action_just_pressed("ui_attack"): change_state(State.ATTACK)

func attack_state(_delta):
	animated_sprite.play("attack")
	velocity.x = 0

# [★수정] 피격 상태: 마찰력을 500 -> 1500으로 높임 (짧게 밀리고 금방 멈춤)
func hit_state(delta):
	animated_sprite.play("hurt")
	if is_on_floor():
		velocity.x = move_toward(velocity.x, 0, 1500 * delta)

# --- 상태 변경 ---

func change_state(new_state):
	if current_state == new_state: return
	current_state = new_state
	
	match new_state:
		State.JUMP:
			velocity.y = jump_velocity
			jump_count = 1
		State.ATTACK:
			hitbox.monitoring = true
			hitbox.visible = true
		State.HIT:
			hurtbox.monitoring = false
			i_frame_timer.start()
		State.SLIDE: pass
		State.IDLE, State.RUN: jump_count = 0

func _on_animated_sprite_2d_animation_finished():
	var anim_name = animated_sprite.animation
	if anim_name == "attack" or anim_name == "sliding" or anim_name == "hurt":
		hitbox.monitoring = false
		hitbox.visible = false
		change_state(State.IDLE)

func _on_i_frame_timer_timeout():
	hurtbox.monitoring = true

# Player.gd 의 기존 take_damage 함수를 지우고 이걸로 바꾸세요

# [★수정] 세 번째 재료(do_knockback)를 추가했습니다. 기본값은 true(넉백 있음)입니다.
func take_damage(_amount, source_pos = null, do_knockback = true):
	if not hurtbox.monitoring: return
	
	# 데미지 입었으니 무적 시간(I-Frame)은 무조건 발동
	hurtbox.set_deferred("monitoring", false)
	i_frame_timer.start()
	
	# [★추가] 넉백을 원하지 않는 경우 (예: 보스 몸통 박치기)
	if do_knockback == false:
		print("슈퍼아머 발동! (데미지는 입지만 밀리지 않음)")
		# 빨갛게 깜빡이는 효과만 주고 끝냄 (상태 변경 X -> 공격 계속 가능)
		var tween = create_tween()
		tween.tween_property(animated_sprite, "modulate", Color.RED, 0.1)
		tween.tween_property(animated_sprite, "modulate", Color.WHITE, 0.1)
		return # 여기서 함수 종료! (아래 넉백 코드는 실행 안 됨)

	# --- 아래는 기존 넉백 로직 (강한 공격 맞았을 때) ---
	print("플레이어 피격! 넉백(Force: ", knockback_force, ")")
	change_state(State.HIT)
	
	if source_pos != null:
		var knockback_dir = (global_position - source_pos).normalized()
		velocity.x = knockback_dir.x * knockback_force
		velocity.y = 0 
	else:
		var dir = 1 if animated_sprite.flip_h else -1
		velocity.x = dir * knockback_force
		velocity.y = 0

func _on_hitbox_area_entered(area):
	if area.is_in_group("enemy_hurtbox"):
		if area.owner and area.owner.has_method("take_damage"):
			area.owner.take_damage(1)
