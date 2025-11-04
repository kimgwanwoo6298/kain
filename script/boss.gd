# Boss.gd (모든 오류가 수정된 최종본)
extends Node2D

# --- 보스의 상태 ---
enum State {
	IDLE,       # 대기
	ATTACK_MELEE, # 근접 공격
	HIT,        # 피격
	DIE         # 죽음
}

# --- 변수 선언 ---
var current_state = State.IDLE
var player_ref = null # 플레이어의 위치를 저장할 변수

# --- 노드 바로가기 ---
@onready var animated_sprite = $AnimatedSprite2D
@onready var detection_range = $DetectionRange
@onready var attack_cooldown = $AttackCooldown
@onready var melee_hitbox = $MeleeHitbox


# --- Godot 내장 함수 (시작) ---

func _ready():
	# [★수정] Godot 4.x의 최신 시그널 연결 방식 (더 안전함)
	# "A가 일어나면 B 함수를 실행해"
	detection_range.body_entered.connect(_on_detection_range_body_entered)
	detection_range.body_exited.connect(_on_detection_range_body_exited)
	animated_sprite.animation_finished.connect(_on_animated_sprite_animation_finished)
	
	# 게임 시작 시, IDLE 상태로 시작
	change_state(State.IDLE)


func _process(_delta):
	# 플레이어 바라보기
	if player_ref != null:
		if player_ref.global_position.x < global_position.x:
			animated_sprite.flip_h = true # 왼쪽 보기
		else:
			animated_sprite.flip_h = false # 오른쪽 보기

	# 상태별 로직 실행
	match current_state:
		State.IDLE:
			idle_state(_delta)
		State.ATTACK_MELEE:
			attack_melee_state(_delta)
		State.HIT:
			hit_state(_delta)
		State.DIE:
			die_state(_delta)

# --- Godot 내장 함수 (끝) ---


# --- ★ 여기서부터가 '빠졌던' 함수들입니다 ★ ---

# --- 상태별 함수 ---

func idle_state(_delta):
	# '대기' 상태의 로직
	if player_ref != null:
		if attack_cooldown.is_stopped():
			change_state(State.ATTACK_MELEE)

func attack_melee_state(_delta):
	# (근접 공격 상태)
	# 모든 로직은 change_state와 _on_animated_sprite_animation_finished에 있습니다.
	pass

func hit_state(_delta):
	pass

func die_state(_delta):
	pass


# --- 상태 변경 함수 ---
func change_state(new_state):
	if current_state == new_state:
		return

	current_state = new_state
	
	match new_state:
		State.IDLE:
			animated_sprite.play("idle")
			
		State.ATTACK_MELEE:
			animated_sprite.play("attack_melee")
			$MeleeHitbox/CollisionShape2D.disabled = false
			attack_cooldown.start()
			
		State.HIT:
			animated_sprite.play("hit")
			
		State.DIE:
			animated_sprite.play("die")


# --- 시그널(신호) 연결 함수 ---

# 애니메이션이 끝났을 때
func _on_animated_sprite_animation_finished():
	if animated_sprite.animation == "attack_melee":
		$MeleeHitbox/CollisionShape2D.disabled = true
		change_state(State.IDLE)
		
	elif animated_sprite.animation == "hit":
		change_state(State.IDLE)


# 플레이어가 인식 범위에 '들어왔을 때'
func _on_detection_range_body_entered(body):
	if body.is_in_group("player"):
		player_ref = body
		print("플레이어 인식: ", player_ref)

# 플레이어가 인식 범위에서 '나갔을 때'
func _on_detection_range_body_exited(body):
	if body == player_ref:
		player_ref = null
		print("플레이어 놓침")
