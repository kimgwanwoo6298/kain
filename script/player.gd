# Player.gd (플레이어 스크립트)
extends CharacterBody2D

# --- 변수 선언 ---
@export var speed: float = 150.0
@export var jump_velocity: float = -300.0
@export var dash_speed: float = 200.0

# 중력 (Godot 프로젝트 설정에서 가져옴)
var gravity = ProjectSettings.get_setting("physics/2d/default_gravity")

# '상태'를 숫자로 정의 (열거형)
enum State {
	IDLE,  # 대기
	RUN,   # 달리기
	JUMP,  # 점프
	ATTACK, # 공격 (수정: 추가)
	HIT,    # 피격 (수정: 추가)
	DASH    #대시
}

# 현재 상태를 저장할 변수
var current_state = State.IDLE

# @onready: 씬이 준비되면 이 노드를 찾아 변수에 할당
@onready var animated_sprite = $AnimatedSprite2D
@onready var hitbox = $Hitbox             #(추가)
@onready var hurtbox = $Hurtbox           #(추가)
@onready var i_frame_timer = $IFrameTimer #(추가)

# --- 씬 준비 ---
func _ready():
	# (추가) 시그널(신호) 연결
	# 1. 무적 타이머가 끝나면 _on_i_frame_timer_timeout 함수 호출
	i_frame_timer.connect("timeout", _on_i_frame_timer_timeout)
	# 2. 애니메이션이 끝나면 _on_animated_sprite_2d_animation_finished 함수 호출
	animated_sprite.connect("animation_finished", _on_animated_sprite_2d_animation_finished)


# --- 매 프레임 실행 (물리) ---
func _physics_process(delta):
	
	# 1. 중력 적용 (HIT 상태가 아닐 때만)
	if not is_on_floor() and current_state != State.HIT:
		velocity.y += gravity * delta

	# 2. 현재 상태에 따라 다른 함수를 호출
	match current_state:
		State.IDLE:
			idle_state(delta)
		State.RUN:
			run_state(delta)
		State.JUMP:
			jump_state(delta)
		State.ATTACK: #(수정: 추가)
			attack_state(delta)
		State.HIT:    #(수정: 추가)
			hit_state(delta)
		State.DASH:
			dash_state(delta)

	# 3. 실제 움직임 적용
	move_and_slide()

# --- 상태별 함수 ---
func idle_state(_delta):
	# (애니메이션 재생)
	animated_sprite.play("idle")
	
	# (조건 체크)
	if Input.is_action_just_pressed("ui_jump"):
		change_state(State.JUMP)
	elif Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right"):
		change_state(State.RUN)
	elif Input.is_action_just_pressed("ui_attack"): #(추가) 'ui_attack'는 입력 맵에서 설정 필요
		change_state(State.ATTACK)

func run_state(_delta):
	# (애니메이션 재생)
	animated_sprite.play("run")

	# (이동 로직)
	var direction = Input.get_axis("ui_left", "ui_right")
	
	if direction:
		# (추가) D키 (ui_dash)를 누르고 있으면 DASH 상태로 변경
		if Input.is_action_pressed("ui_dash"):
			change_state(State.DASH)
			return # (중요) DASH로 상태가 바뀌면 run_state의 나머지 로직은 실행 안 함
		
		velocity.x = direction * speed
		animated_sprite.flip_h = (direction < 0)
	else:
		velocity.x = 0
		change_state(State.IDLE)

	# (조건 체크)
	if Input.is_action_just_pressed("ui_jump"):
		change_state(State.JUMP)
	elif Input.is_action_just_pressed("ui_attack"): #(추가) 'ui_attack'는 입력 맵에서 설정 필요
		change_state(State.ATTACK)


func dash_state(_delta):
	# (애니메이션 재생)
	animated_sprite.play("dash") # "dash" 애니메이션 재생

	# (이동 로직)
	var direction = Input.get_axis("ui_left", "ui_right")
	
	if direction:
		velocity.x = direction * dash_speed # (중요) dash_speed 사용
		animated_sprite.flip_h = (direction < 0)
	else:
		velocity.x = 0
		change_state(State.IDLE) # 멈추면 IDLE로

	# (조건 체크 - 상태 전환)
	# 1. D키(ui_dash)를 떼면 RUN 상태로
	if not Input.is_action_pressed("ui_dash"):
		change_state(State.RUN)
	# 2. 점프
	elif Input.is_action_just_pressed("ui_jump"):
		change_state(State.JUMP)
	# 3. 공격
	elif Input.is_action_just_pressed("ui_attack"):
		change_state(State.ATTACK)


func jump_state(_delta):
	# (애니메이션 재생)
	animated_sprite.play("jump")
	
	# (이동 로직 - 공중에서도 좌우 이동)
	var direction = Input.get_axis("ui_left", "ui_right")
	if direction:
		velocity.x = direction * speed
		animated_sprite.flip_h = (direction < 0)
	else:
		velocity.x = 0

	# (조건 체크)
	if is_on_floor():
		if Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right"):
			change_state(State.RUN)
		else:
			change_state(State.IDLE)

#(추가) ---
func attack_state(_delta):
	# (애니메이션 재생)
	animated_sprite.play("attack")
	
	# (이동 로직) - 공격 중에는 멈추거나, 느리게 이동
	velocity.x = 0
	# (또는) velocity.x = move_toward(velocity.x, 0, speed * 0.5) # 부드럽게 감속

func hit_state(_delta):
	# (애니메이션 재생) - 'hit' 애니메이션이 있다면
	# animated_sprite.play("hit")
	
	# (피격 시 뒤로 살짝 밀려나는 로직 - 선택 사항)
	# velocity.x = 넉백방향 * 넉백속도
	pass
#(추가 끝) ---


# --- 상태 변경 함수 (중요) ---
func change_state(new_state):
	# 같은 상태로 변경 요청 시 무시
	if current_state == new_state:
		return

	current_state = new_state
	
	# (상태별 '진입' 시 해야 할 일)
	match new_state:
		State.JUMP:
			velocity.y = jump_velocity
		
		State.ATTACK: #(추가)
			# Hitbox 활성화 (attack 애니메이션의 특정 프레임에서 하는 것이 더 정확함)
			# 여기서는 간단히 상태 진입 시 활성화
			# (더 정확한 구현은 AnimationPlayer나 animated_sprite의 frame_changed 시그널 이용)
			hitbox.monitoring = true # Hitbox가 감지 시작
			hitbox.visible = true     # (디버깅용)
			
		State.HIT: #(추가)
			# 피격 상태 진입 시
			hurtbox.monitoring = false # Hurtbox 비활성화 (무적 시작)
			i_frame_timer.start()      # 무적 타이머 시작
			
		State.IDLE:
			pass
		State.RUN:
			pass

# --- 피격 처리 함수 (추가) ---
func take_damage(amount):
	# 무적 상태(Hurtbox가 꺼진 상태)에서는 피해를 입지 않음
	if not hurtbox.monitoring:
		return

	# Global.player_hp -= amount (Global 스크립트가 있을 경우)
	print("플레이어 피격! 체력 감소:", amount)
	change_state(State.HIT)


# --- 시그널 핸들러 (추가) ---

# (추가) 무적 타이머가 끝났을 때 호출됨
func _on_i_frame_timer_timeout():
	hurtbox.monitoring = true # Hurtbox 다시 활성화 (무적 끝)
	
	# (선택) 피격 상태에서 IDLE로 강제 전환
	if current_state == State.HIT:
		change_state(State.IDLE)

# (추가) 애니메이션 재생이 끝났을 때 호출됨
func _on_animated_sprite_2d_animation_finished():
	# 'attack' 애니메이션이 끝난 것이라면
	if animated_sprite.animation == "attack":
		hitbox.monitoring = false # Hitbox 비활성화
		hitbox.visible = false    # (디버깅용)
		change_state(State.IDLE) # 대기 상태로 변경


# 'Hitbox'의 area_entered 시그널에 연결된 함수
func _on_hitbox_area_entered(area):
	# B님의 Hurtbox가 "enemy_hurtbox" 그룹에 속해있다고 가정
	# (이 그룹명은 B님과 확인해 보세요)
	if area.is_in_group("enemy_hurtbox"):

		# 미션에서 'body.take_damage(1)'을 호출하라고 했지만,
		# area_entered는 Area2D를 반환하므로 area의 'owner'(보스 본체)를 호출해야 합니다.
		if area.owner and area.owner.has_method("take_damage"):
			area.owner.take_damage(1)

		# 만약 B님의 Hurtbox 자체가 take_damage 함수를 가지고 있다면
		# elif area.has_method("take_damage"):
		#	area.take_damage(1)
