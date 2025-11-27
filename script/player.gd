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

# [추가] 공격력 변수 (기본값 3)
@export var damage: int = 3

@export var heart_full_texture: Texture2D
@export var heart_half_texture: Texture2D
@export var heart_empty_texture: Texture2D

# --- [3] 상태 머신 설정 ---
# [수정] DIE 상태 추가됨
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
	
	# [★추가] 게임 시작 시 확실하게 '맞을 준비'를 시킴
	hurtbox.monitoring = true
	
	current_hp = max_hp
	
	await get_tree().create_timer(0.1).timeout
	update_heart_ui()

func _physics_process(delta):
	# [중요] 죽었으면 물리 연산(움직임) 중단 (중력은 적용해도 됨)
	if current_state == State.DIE:
		velocity.x = 0
		if not is_on_floor():
			velocity.y += gravity * delta
		move_and_slide()
		return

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
		if direction < 0:
			animated_sprite.flip_h = true
			hitbox.position.x = -abs(hitbox.position.x) 
		else:
			animated_sprite.flip_h = false
			hitbox.position.x = abs(hitbox.position.x)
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
			hitbox.position.x = -abs(hitbox.position.x)
		else:
			animated_sprite.flip_h = false
			hitbox.position.x = abs(hitbox.position.x)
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
	
	if dash_dir < 0:
		animated_sprite.flip_h = true
		hitbox.position.x = -abs(hitbox.position.x)
	else:
		animated_sprite.flip_h = false
		hitbox.position.x = abs(hitbox.position.x)

	if Input.is_action_just_pressed("ui_down"): change_state(State.SLIDE); return
	if Input.is_action_just_pressed("ui_jump"): change_state(State.JUMP); return
	if not Input.is_action_pressed("ui_dash"): change_state(State.RUN)
	elif Input.is_action_just_pressed("ui_attack"): change_state(State.ATTACK)

func attack_state(_delta):
	animated_sprite.play("attack")
	velocity.x = 0

func hit_state(delta):
	animated_sprite.play("hurt")
	if is_on_floor():
		velocity.x = move_toward(velocity.x, 0, 1500 * delta)

# --- 상태 변경 함수 ---

func change_state(new_state):
	# 이미 죽었으면 상태 변경 불가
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
			# [추가] 사망 상태 처리
			velocity.x = 0
			animated_sprite.play("die")
			# 더 이상 맞지 않도록 설정
			hurtbox.set_deferred("monitoring", false)
			hitbox.set_deferred("monitoring", false)
		State.SLIDE: pass
		State.IDLE, State.RUN: jump_count = 0

func _on_animated_sprite_2d_animation_finished():
	var anim_name = animated_sprite.animation
	
	# [추가] 사망 모션이 끝나면 게임 오버 화면으로 이동
	if anim_name == "die":
		print("사망 애니메이션 종료 -> 게임 오버")
		# 여기서 3초 동안 멈춰서 기다립니다.
		await get_tree().create_timer(2.0).timeout
		
		get_tree().change_scene_to_file("res://scenes/game_over.tscn")
		return

	if anim_name == "attack" or anim_name == "sliding" or anim_name == "hurt":
		hitbox.monitoring = false
		hitbox.monitorable = false
		hitbox.visible = false
		
		# 죽지 않았을 때만 IDLE로 복귀
		if current_state != State.DIE:
			change_state(State.IDLE)

func _on_i_frame_timer_timeout():
	if current_state != State.DIE:
		hurtbox.monitoring = true

# --- [5] 데미지 및 체력 UI 관리 ---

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
	if current_state == State.DIE: return # 이미 죽었으면 무시
	if not hurtbox.monitoring: return 
	
	# 1. 체력 감소
	current_hp -= amount
	if current_hp < 0: current_hp = 0
	
	update_heart_ui()
	
	# 2. 사망 처리 (수정됨)
	if current_hp <= 0:
		print("체력 0 -> 사망 상태로 전환")
		change_state(State.DIE)
		return # 이후 무적시간/넉백 로직 실행 안 함
	
	# 3. 무적 시간 발동
	hurtbox.set_deferred("monitoring", false)
	i_frame_timer.start()
	
	# 4. 슈퍼아머 체크
	if do_knockback == false:
		var tween = create_tween()
		tween.tween_property(animated_sprite, "modulate", Color.RED, 0.1)
		tween.tween_property(animated_sprite, "modulate", Color.WHITE, 0.1)
		return 

	# 5. 넉백 적용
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
