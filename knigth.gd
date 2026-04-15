extends CharacterBody2D

# --- Parámetros ajustables ---
@export var GRAVITY = 1200.0
@export var MAX_JUMP_FORCE = -350.0
@export var MIN_JUMP_FORCE = -100.0
@export var JUMP_HORIZONTAL_SPEED = 200.0
@export var WALK_SPEED = 100.0
@export var BOUNCE_FACTOR = 0.7 
@export var STUN_THRESHOLD = 850.0
@export var STEP_INTERVAL = 0.25 
@export var CAMARA_X_FIJA = 160.0 # Ajusta al centro de tu nivel (ej. 320/2)

# --- REFERENCIAS (ASIGNAR EN INSPECTOR) ---
@export var interfaz_victoria: CanvasLayer 
@export var interfaz_inicio: CanvasLayer 

# --- NODOS INTERNOS ---
@onready var sprite = $AnimatedSprite2D
@onready var sfx_pasos = $SfxPasos
@onready var sfx_salto = $SfxSalto
@onready var camara = $Camera2D

# --- NODOS EXTERNOS (Ajusta la ruta si es necesario) ---
@onready var musica_menu = $"../MusicaMenu" 
@onready var musica_juego = $"../MusicaJuego"

# --- Variables de estado ---
var jump_charge = 0.0
var max_charge_time = 0.8
var is_charging = false
var is_stunned = false
var ha_ganado = false 
var juego_iniciado = false 
var last_direction = 1 
var step_timer = 0.0
var touches = {} 

func _ready():
	# Configuración inicial de audio
	if musica_menu: musica_menu.play()
	if musica_juego: musica_juego.stop()
	
	# Configuración de cámara
	if camara:
		camara.set_as_top_level(true) # Desvincular movimiento automático

func _input(event):
	# Iniciar juego con Espacio
	if not juego_iniciado:
		if event.is_action_pressed("ui_accept"):
			comenzar_juego()
		return

	if ha_ganado: return 
	
	# Soporte Touch e iPad
	if event is InputEventMouseButton:
		if event.pressed: touches[0] = event.position
		else: touches.erase(0)
	if event is InputEventScreenTouch:
		if event.pressed: touches[event.index] = event.position
		else: touches.erase(event.index)

func _physics_process(delta):
	# Bloqueo si no ha empezado o si ya ganó
	if not juego_iniciado or ha_ganado:
		velocity = Vector2.ZERO 
		actualizar_camara()
		if ha_ganado and Input.is_action_just_pressed("ui_accept"):
			get_tree().reload_current_scene() 
		return

	# 1. Gravedad
	if not is_on_floor():
		velocity.y += GRAVITY * delta
		if sfx_pasos.playing: sfx_pasos.stop()
	else:
		if velocity.y > STUN_THRESHOLD: aplicar_stun()
		if not is_stunned:
			if not is_charging: handle_walk_input()
			handle_jump_input(delta)

	var pre_vel = velocity
	move_and_slide()

	# 2. Rebote en paredes
	if is_on_wall() and not is_on_floor():
		velocity.x = -pre_vel.x * BOUNCE_FACTOR
		velocity.y = pre_vel.y * 0.8
		last_direction = sign(velocity.x)
		sprite.flip_h = velocity.x < 0

	# 3. Visuales, Audio y Cámara
	update_animations()
	handle_audio_logic(delta)
	actualizar_camara()

func actualizar_camara():
	if camara:
		# Mantiene X fija y sigue Y del caballero
		camara.global_position.x = CAMARA_X_FIJA
		camara.global_position.y = global_position.y

func comenzar_juego():
	juego_iniciado = true
	if interfaz_inicio: interfaz_inicio.visible = false
	if musica_menu: musica_menu.stop()
	if musica_juego: musica_juego.play()

func handle_walk_input():
	var move_input = Input.get_axis("ui_left", "ui_right")
	# Lógica para iPad/Touch
	if move_input == 0:
		var mid = get_viewport_rect().size.x / 2
		var left = false; var right = false
		for id in touches:
			if touches[id].x < mid: left = true
			else: right = true
		if left and not right: move_input = -1
		elif right and not left: move_input = 1
	
	if move_input != 0:
		velocity.x = move_input * WALK_SPEED
		last_direction = move_input
		sprite.flip_h = move_input < 0
	else:
		velocity.x = move_toward(velocity.x, 0.0, float(WALK_SPEED))

func handle_jump_input(delta):
	var mid = get_viewport_rect().size.x / 2
	var left = false; var right = false
	for id in touches:
		if touches[id].x < mid: left = true
		else: right = true
	
	var jump_key = Input.is_action_pressed("ui_accept")
	var touch_jump = left and right
	
	if (Input.is_action_just_pressed("ui_accept") or touch_jump) and not is_charging:
		is_charging = true
		jump_charge = 0.0
		velocity.x = 0 

	if is_charging:
		jump_charge = min(jump_charge + delta, max_charge_time)
		if not (jump_key or touch_jump): execute_jump()

func execute_jump():
	is_charging = false
	sfx_salto.play()
	var power = jump_charge / max_charge_time
	velocity.y = lerp(MIN_JUMP_FORCE, MAX_JUMP_FORCE, power)
	velocity.x = JUMP_HORIZONTAL_SPEED * last_direction

func handle_audio_logic(delta):
	if is_on_floor() and abs(velocity.x) > 10.0 and not is_charging and not is_stunned:
		step_timer -= delta
		if step_timer <= 0:
			sfx_pasos.play()
			step_timer = STEP_INTERVAL
	else:
		step_timer = 0.05 

func aplicar_stun():
	is_stunned = true
	velocity = Vector2.ZERO
	if sfx_pasos.playing: sfx_pasos.stop()
	sprite.play("stun") 
	await get_tree().create_timer(1.2).timeout
	is_stunned = false 

func update_animations():
	if not juego_iniciado or ha_ganado:
		sprite.play("idle")
		return
	if is_stunned: return
	if is_charging: sprite.play("charge")
	elif not is_on_floor(): sprite.play("jump")
	elif abs(velocity.x) > 5.0: sprite.play("walk")
	else: sprite.play("idle")

# --- SEÑALES ---
func _on_bandera_body_entered(body):
	if body == self:
		ganar_juego()

func ganar_juego():
	if not ha_ganado:
		ha_ganado = true
		if interfaz_victoria: interfaz_victoria.visible = true
		if sfx_pasos.playing: sfx_pasos.stop()
		if musica_juego: musica_juego.volume_db = -15
