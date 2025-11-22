# Player.gd (대시 중 슬라이딩 추가 + 즉발 이동)
extends CharacterBody2D

# --- 속도 설정 ---
@export var speed: float = 150.0       # 기본 이동 속도
@export var jump_velocity: float = -400.0
@export var dash_speed: float = 300.0
@export var slide_speed: float = 200.0 # 슬라이딩 속도

var gravity = ProjectSettings.get_setting("physics/2d/default_gravity")

enum State {
	IDLE, RUN, JUMP, ATTACK, HIT, DASH, SLIDE
}

var current_state = State.IDLE

@onready var animated_sprite = $AnimatedSprite2D
@onready var hitbox = $Hitbox
@onready var hurtbox = $Hurtbox
@onready var i_frame_timer = $IFrameTimer

# --- 초기화 ---
func _ready():
	i_frame_timer.connect("timeout", _on_i_frame_timer_timeout)
	animated_sprite.connect("animation_finished", _on_animated_sprite_2d_animation_finished)
	
	# 게임 시작 시 공격 판정 꺼두기
	hitbox.monitoring = false 

# --- 물리 처리 루프 ---
func _physics_process(delta):
	# 중력 적용
	if not is_on_floor() and current_state != State.HIT:
		velocity.y += gravity * delta

	match current_state:
		State.IDLE:
			idle_state(delta)
		State.RUN:
			run_state(delta)
		State.JUMP:
			jump_state(delta)
		State.ATTACK:
			attack_state(delta)
		State.HIT:
			hit_state(delta)
		State.DASH:
			dash_state(delta)
		State.SLIDE:
			slide_state(delta)

	move_and_slide()

# --- 상태별 로직 함수들 ---

func idle_state(_delta):
	animated_sprite.play("idle")
	velocity.x = 0

	if Input.is_action_just_pressed("ui_jump"):
		change_state(State.JUMP)
	elif Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right"):
		change_state(State.RUN)
	elif Input.is_action_just_pressed("ui_attack"):
		change_state(State.ATTACK)

func run_state(_delta):
	animated_sprite.play("run")
	var direction = Input.get_axis("ui_left", "ui_right")
	
	if direction:
		velocity.x = direction * speed
		animated_sprite.flip_h = (direction < 0)
	else:
		velocity.x = 0
		change_state(State.IDLE)

	# [유지] 달리는 중 아래키 누르면 슬라이딩
	if Input.is_action_just_pressed("ui_down"):
		change_state(State.SLIDE)
		return

	if Input.is_action_pressed("ui_dash"):
		change_state(State.DASH)
	elif Input.is_action_just_pressed("ui_jump"):
		change_state(State.JUMP)
	elif Input.is_action_just_pressed("ui_attack"):
		change_state(State.ATTACK)

func slide_state(_delta):
	animated_sprite.play("sliding")
	
	var direction = -1 if animated_sprite.flip_h else 1
	
	# 슬라이딩 속도로 이동
	velocity.x = direction * slide_speed

func dash_state(_delta):
	animated_sprite.play("dash")
	var direction = Input.get_axis("ui_left", "ui_right")
	
	var dash_dir = direction
	if dash_dir == 0:
		dash_dir = -1 if animated_sprite.flip_h else 1
		
	velocity.x = dash_dir * dash_speed
	animated_sprite.flip_h = (dash_dir < 0)

	# [★추가됨] 대시 중에도 아래키 누르면 슬라이딩 발동!
	if Input.is_action_just_pressed("ui_down"):
		change_state(State.SLIDE)
		return

	if not Input.is_action_pressed("ui_dash"):
		change_state(State.RUN)
	elif Input.is_action_just_pressed("ui_jump"):
		change_state(State.JUMP)
	elif Input.is_action_just_pressed("ui_attack"):
		change_state(State.ATTACK)

func jump_state(_delta):
	animated_sprite.play("jump")
	var direction = Input.get_axis("ui_left", "ui_right")
	
	if direction:
		velocity.x = direction * speed
		animated_sprite.flip_h = (direction < 0)
	else:
		velocity.x = 0

	if is_on_floor():
		if direction:
			change_state(State.RUN)
		else:
			change_state(State.IDLE)

func attack_state(_delta):
	animated_sprite.play("attack")
	velocity.x = 0

func hit_state(_delta):
	velocity.x = 0

# --- 상태 변경 및 이벤트 처리 ---

func change_state(new_state):
	if current_state == new_state: return
	current_state = new_state
	
	match new_state:
		State.JUMP:
			velocity.y = jump_velocity
		State.ATTACK:
			hitbox.monitoring = true
			hitbox.visible = true
		State.HIT:
			hurtbox.monitoring = false
			i_frame_timer.start()
		State.SLIDE:
			pass
		State.IDLE, State.RUN:
			pass

func _on_animated_sprite_2d_animation_finished():
	var anim_name = animated_sprite.animation
	
	if anim_name == "attack":
		hitbox.monitoring = false
		hitbox.visible = false
		change_state(State.IDLE)
	elif anim_name == "sliding":
		change_state(State.IDLE)

func _on_i_frame_timer_timeout():
	hurtbox.monitoring = true
	if current_state == State.HIT:
		change_state(State.IDLE)

func take_damage(amount):
	if not hurtbox.monitoring: return
	print("플레이어 피격! 체력 감소:", amount)
	change_state(State.HIT)

func _on_hitbox_area_entered(area):
	if area.is_in_group("enemy_hurtbox"):
		if area.owner and area.owner.has_method("take_damage"):
			area.owner.take_damage(1)
