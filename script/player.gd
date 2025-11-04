# Player.gd (플레이어 스크립트)
extends CharacterBody2D

# --- 변수 선언 ---
@export var speed: float = 150.0
@export var jump_velocity: float = -300.0

# 중력 (Godot 프로젝트 설정에서 가져옴)
var gravity = ProjectSettings.get_setting("physics/2d/default_gravity")

# '상태'를 숫자로 정의 (열거형)
enum State {
	IDLE,  # 대기
	RUN,   # 달리기
	JUMP   # 점프
	# (나중에 여기에 ATTACK, HIT 등을 추가할 겁니다)
}

# 현재 상태를 저장할 변수
var current_state = State.IDLE

# @onready: 씬이 준비되면 이 노드를 찾아 변수에 할당
@onready var animated_sprite = $AnimatedSprite2D

# --- 매 프레임 실행 (물리) ---
func _physics_process(delta):
	
	# 1. 중력 적용
	if not is_on_floor():
		velocity.y += gravity * delta

	# 2. 현재 상태에 따라 다른 함수를 호출
	# (이것이 '상태 기계'의 핵심입니다)
	match current_state:
		State.IDLE:
			idle_state(delta)
		State.RUN:
			run_state(delta)
		State.JUMP:
			jump_state(delta)

	# 3. 실제 움직임 적용
	move_and_slide()

# --- 상태별 함수 ---
func idle_state(_delta):
	# (애니메이션 재생)
	animated_sprite.play("idle")
	
	# (조건 체크)
	# 1. 점프 키를 누르면?
	if Input.is_action_just_pressed("ui_accept"): # 'ui_accept'는 스페이스바 기본값
		change_state(State.JUMP)
	# 2. 좌우 키를 누르면?
	elif Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right"):
		change_state(State.RUN)

func run_state(_delta):
	# (애니메이션 재생)
	animated_sprite.play("run")

	# (이동 로직)
	var direction = Input.get_axis("ui_left", "ui_right")
	
	if direction:
		velocity.x = direction * speed
		animated_sprite.flip_h = (direction < 0) # 방향에 맞게 좌우 반전
	else:
		velocity.x = 0
		change_state(State.IDLE) # 멈추면 IDLE로

	# (조건 체크)
	if Input.is_action_just_pressed("ui_accept"):
		change_state(State.JUMP)

func jump_state(_delta):
	# (애니메이션 재생)
	animated_sprite.play("jump")

	# (점프 로직 - 점프는 상태에 진입할 때 딱 한 번만 실행되어야 함)
	# (이 로직은 change_state 함수에서 처리)
	
	# (이동 로직 - 공중에서도 좌우 이동)
	var direction = Input.get_axis("ui_left", "ui_right")
	if direction:
		velocity.x = direction * speed
		animated_sprite.flip_h = (direction < 0)
	else:
		velocity.x = 0

	# (조건 체크)
	if is_on_floor():
		# 땅에 닿았을 때, 키를 누르고 있으면 RUN, 아니면 IDLE
		if Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right"):
			change_state(State.RUN)
		else:
			change_state(State.IDLE)


# --- 상태 변경 함수 (중요) ---
func change_state(new_state):
	# (새 상태가 들어오면)
	current_state = new_state
	
	# (상태별 '진입' 시 해야 할 일)
	match new_state:
		State.JUMP:
			# 점프 상태로 '바뀌는 순간'에만 y축 속도를 줍니다.
			velocity.y = jump_velocity
		
		State.IDLE:
			pass
		State.RUN:
			pass
