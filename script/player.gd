extends CharacterBody2D

# --- [1] 속도 및 물리 설정 ---
@export var speed: float = 150.0
@export var jump_velocity: float = -400.0
@export var dash_speed: float = 300.0
@export var slide_speed: float = 350.0
@export var knockback_force: float = 350.0 # 강한 넉백

@export var max_jumps: int = 2
var jump_count: int = 0
var gravity = ProjectSettings.get_setting("physics/2d/default_gravity")

# --- [2] 체력 및 UI 설정 ---
@export var max_hp: int = 5         # 화면에 배치한 하트 개수와 똑같이 설정하세요!
var current_hp: int = 5

@export var heart_full_texture: Texture2D   # 인스펙터에 꽉 찬 하트 넣기
@export var heart_empty_texture: Texture2D  # 인스펙터에 빈 하트 넣기

# --- [3] 상태 머신 설정 ---
enum State { IDLE, RUN, JUMP, ATTACK, HIT, DASH, SLIDE }
var current_state = State.IDLE

# --- [4] 노드 가져오기 ---
@onready var animated_sprite = $AnimatedSprite2D
@onready var hitbox = $Hitbox
@onready var hurtbox = $Hurtbox
@onready var i_frame_timer = $IFrameTimer

# [중요] 씬 트리 구조가 HUD -> HBoxContainer 맞는지 확인하세요.
@onready var heart_container = $HUD/HBoxContainer 

func _ready():
	# 시그널 연결
	i_frame_timer.connect("timeout", _on_i_frame_timer_timeout)
	animated_sprite.connect("animation_finished", _on_animated_sprite_2d_animation_finished)
	
	# 히트박스 초기화 (꺼둠)
	hitbox.monitoring = false 
	hitbox.monitorable = false 
	
	# 체력 및 UI 초기화
	current_hp = max_hp
	update_heart_ui()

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
		
		# [방향 전환 로직] 왼쪽 보면 히트박스도 왼쪽으로!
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
		
		# 점프 중에도 방향 전환 반영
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
	
	# 대시 중 방향 설정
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
		velocity.x = move_toward(velocity.x, 0, 1500 * delta) # 마찰력

# --- 상태 변경 함수 ---

func change_state(new_state):
	if current_state == new_state: return
	current_state = new_state
	
	match new_state:
		State.JUMP:
			velocity.y = jump_velocity
			jump_count = 1
		State.ATTACK:
			# [공격 시작] 히트박스 켜기 (감지 기능 + 피격 가능 상태)
			hitbox.monitoring = true
			hitbox.monitorable = true 
			hitbox.visible = true
		State.HIT:
			hurtbox.monitoring = false
			i_frame_timer.start()
		State.SLIDE: pass
		State.IDLE, State.RUN: jump_count = 0

func _on_animated_sprite_2d_animation_finished():
	var anim_name = animated_sprite.animation
	if anim_name == "attack" or anim_name == "sliding" or anim_name == "hurt":
		# [공격 종료] 히트박스 끄기
		hitbox.monitoring = false
		hitbox.monitorable = false
		hitbox.visible = false
		change_state(State.IDLE)

func _on_i_frame_timer_timeout():
	hurtbox.monitoring = true

# --- [5] 데미지 및 체력 UI 관리 ---

func update_heart_ui():
	# 배치된 하트 이미지들을 가져와서 체력에 맞게 그림 바꾸기
	if heart_container == null: return # 에러 방지
	var hearts = heart_container.get_children()
	
	for i in range(hearts.size()):
		if i < current_hp:
			hearts[i].texture = heart_full_texture
		else:
			hearts[i].texture = heart_empty_texture

func take_damage(amount, source_pos = null, do_knockback = true):
	if not hurtbox.monitoring: return
	
	# 1. 체력 감소 및 UI 갱신
	current_hp -= amount
	if current_hp < 0: current_hp = 0
	update_heart_ui()
	
	# 2. 사망 처리
	if current_hp <= 0:
		print("플레이어 사망!")
		
		# [중요] 게임 오버 씬으로 이동!
		# "res://scenes/game_over.tscn" 부분은 C님이 만드신 파일의 '진짜 경로'여야 합니다.
		# (파일 시스템에서 game_over.tscn 우클릭 -> '경로 복사' 해서 붙여넣으세요)
		get_tree().change_scene_to_file("res://scenes/game_over.tscn")
	
	# 3. 무적 시간 발동
	hurtbox.set_deferred("monitoring", false)
	i_frame_timer.start()
	
	# 4. 슈퍼아머(넉백 없음) 체크
	if do_knockback == false:
		print("슈퍼아머 발동!")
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

# 내가 적을 때렸을 때
func _on_hitbox_area_entered(area):
	if area.is_in_group("enemy_hurtbox"):
		if area.owner and area.owner.has_method("take_damage"):
			area.owner.take_damage(1)
