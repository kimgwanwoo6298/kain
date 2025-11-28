extends CharacterBody2D

# --- [1] 속도 및 물리 설정 ---
@export var speed: float = 150.0
@export var jump_velocity: float = -400.0
@export var dash_speed: float = 300.0
@export var slide_speed: float = 350.0
@export var knockback_force: float = 350.0 

@export var max_jumps: int = 2
var jump_count: int = 0
var gravity = ProjectSettings.get_setting("physics/2d/default_gravity")

# --- [2] 체력 및 UI 설정 ---
@export var max_hp: int = 20 
var current_hp: int = 20

# 공격력 변수
@export var damage: int = 3

@export var heart_full_texture: Texture2D
@export var heart_half_texture: Texture2D
@export var heart_empty_texture: Texture2D

# [추가] 자동 회복 관련 변수
var regen_delay_timer: Timer = null
var regen_tick_timer: Timer = null

# --- [3] 상태 머신 설정 ---
enum State { IDLE, RUN, JUMP, ATTACK, HIT, DASH, SLIDE, DIE }
var current_state = State.IDLE

# --- [4] 노드 가져오기 ---
@onready var animated_sprite = $AnimatedSprite2D
@onready var hitbox = $Hitbox
@onready var hurtbox = $Hurtbox
@onready var i_frame_timer = $IFrameTimer
@onready var heart_container = $HPhud/HBoxContainer 

func _ready():
	i_frame_timer.connect("timeout", _on_i_frame_timer_timeout)
	animated_sprite.connect("animation_finished", _on_animated_sprite_2d_animation_finished)
	
	hitbox.monitoring = false 
	hitbox.monitorable = false 
	hurtbox.monitoring = true
	
	current_hp = max_hp
	
	# [추가] 자동 회복 타이머 생성 및 설정 (코드에서 직접 생성)
	setup_regen_system()
	
	await get_tree().create_timer(0.1).timeout
	update_heart_ui()

# [추가] 회복 시스템 초기화 함수
func setup_regen_system():
	# 1. 대기 타이머 (5초)
	regen_delay_timer = Timer.new()
	regen_delay_timer.wait_time = 5.0
	regen_delay_timer.one_shot = true # 한 번만 실행
	regen_delay_timer.timeout.connect(_on_regen_delay_timeout)
	add_child(regen_delay_timer)
	
	# 2. 회복 타이머 (1초 간격)
	regen_tick_timer = Timer.new()
	regen_tick_timer.wait_time = 1.0
	regen_tick_timer.one_shot = false # 반복 실행
	regen_tick_timer.timeout.connect(_on_regen_tick_timeout)
	add_child(regen_tick_timer)

func _physics_process(delta):
	if current_state == State.DIE:
		velocity.x = 0
		if not is_on_floor():
			velocity.y += gravity * delta
		move_and_slide()
		return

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
		if direction < 0:
			animated_sprite.flip_h = true
			hitbox.scale.x = -1 
		else:
			animated_sprite.flip_h = false
			hitbox.scale.x = 1  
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
		if direction < 0:
			animated_sprite.flip_h = true
			hitbox.scale.x = -1
		else:
			animated_sprite.flip_h = false
			hitbox.scale.x = 1
	else:
		velocity.x = 0

	if Input.is_action_just_pressed("ui_jump") and jump_count < max_jumps:
		velocity.y = jump_velocity
		jump_count += 1
		animated_sprite.frame = 0 
		animated_sprite.play("jump")

	if Input.is_action_just_pressed("ui_attack"):
		change_state(State.ATTACK)
		return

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
	
	if dash_dir < 0:
		animated_sprite.flip_h = true
		hitbox.scale.x = -1
	else:
		animated_sprite.flip_h = false
		hitbox.scale.x = 1

	if Input.is_action_just_pressed("ui_down"): change_state(State.SLIDE); return
	if Input.is_action_just_pressed("ui_jump"): change_state(State.JUMP); return
	if not Input.is_action_pressed("ui_dash"): change_state(State.RUN)
	elif Input.is_action_just_pressed("ui_attack"): change_state(State.ATTACK)

func attack_state(_delta):
	animated_sprite.play("attack")
	if is_on_floor():
		velocity.x = 0 
	else:
		var direction = Input.get_axis("ui_left", "ui_right")
		if direction:
			velocity.x = direction * speed
			if direction < 0:
				animated_sprite.flip_h = true
				hitbox.scale.x = -1
			else:
				animated_sprite.flip_h = false
				hitbox.scale.x = 1

func hit_state(delta):
	animated_sprite.play("hurt")
	if is_on_floor():
		velocity.x = move_toward(velocity.x, 0, 1500 * delta)

# --- 상태 변경 함수 ---

func change_state(new_state):
	if current_state == State.DIE: return
	if current_state == new_state: return
	
	current_state = new_state
	
	match new_state:
		State.JUMP:
			velocity.y = jump_velocity
			jump_count = 1
		State.ATTACK:
			hitbox.monitoring = true
			hitbox.monitorable = true 
			hitbox.visible = true
		State.HIT:
			hurtbox.monitoring = false
			i_frame_timer.start()
		State.DIE:
			velocity.x = 0
			animated_sprite.play("die")
			hurtbox.set_deferred("monitoring", false)
			hitbox.set_deferred("monitoring", false)
		State.SLIDE: pass
		State.IDLE, State.RUN: jump_count = 0

func _on_animated_sprite_2d_animation_finished():
	var anim_name = animated_sprite.animation
	
	if anim_name == "die":
		await get_tree().create_timer(2.0).timeout
		get_tree().change_scene_to_file("res://scenes/game_over.tscn")
		return

	if anim_name == "attack":
		hitbox.monitoring = false
		hitbox.monitorable = false
		hitbox.visible = false
		if current_state != State.DIE:
			if is_on_floor(): change_state(State.IDLE)
			else: change_state(State.JUMP)

	elif anim_name == "sliding" or anim_name == "hurt":
		hitbox.monitoring = false
		hitbox.monitorable = false
		hitbox.visible = false
		if current_state != State.DIE:
			change_state(State.IDLE)

func _on_i_frame_timer_timeout():
	if current_state != State.DIE:
		hurtbox.monitoring = true

# --- [추가됨] 자동 회복 로직 ---

# 1. 5초가 지났을 때 (이제 회복 시작!)
func _on_regen_delay_timeout():
	print(">>> 5초 경과: 자동 회복 시작")
	regen_tick_timer.start() # 1초 간격 회복 타이머 켜기

# 2. 1초마다 실행 (체력 +1)
func _on_regen_tick_timeout():
	# 체력이 꽉 찼으면 멈춤
	if current_hp >= max_hp:
		regen_tick_timer.stop()
		return
		
	# 체력 회복
	current_hp += 1
	if current_hp > max_hp: current_hp = max_hp
	
	# UI 갱신
	update_heart_ui()
	print(">>> 체력 회복중... 현재: ", current_hp)

# -----------------------------

func update_heart_ui():
	if heart_container == null: return
	var hearts = heart_container.get_children()
	
	for i in range(hearts.size()):
		var heart_value = (i + 1) * 2  
		var current_heart = hearts[i]
		
		current_heart.custom_minimum_size = Vector2(348, 348)
		current_heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		current_heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		
		if current_hp >= heart_value:
			current_heart.texture = heart_full_texture
		elif current_hp == heart_value - 1:
			if heart_half_texture != null:
				current_heart.texture = heart_half_texture
			else:
				current_heart.texture = heart_empty_texture
		else:
			current_heart.texture = heart_empty_texture

func take_damage(amount, source_pos = null, do_knockback = true):
	if current_state == State.DIE: return 
	if not hurtbox.monitoring: return 
	
	# [추가] 맞았으니까 회복 중단 및 대기 시간 리셋!
	regen_tick_timer.stop() # 회복 멈춰!
	regen_delay_timer.start() # 다시 5초 세기 시작!
	
	current_hp -= amount
	if current_hp < 0: current_hp = 0
	
	update_heart_ui()
	
	if current_hp <= 0:
		change_state(State.DIE)
		return 
	
	hurtbox.set_deferred("monitoring", false)
	i_frame_timer.start()
	
	if do_knockback == false:
		var tween = create_tween()
		tween.tween_property(animated_sprite, "modulate", Color.RED, 0.1)
		tween.tween_property(animated_sprite, "modulate", Color.WHITE, 0.1)
		return 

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
			area.owner.take_damage(damage)
