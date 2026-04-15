extends Control

@onready var boton_reiniciar = $Button # Asegúrate de que el nodo se llame Button

func _ready():
	# 1. Forzar que el botón sea lo primero que "mire" el teclado
	boton_reiniciar.grab_focus()
	
	# 2. Conectar la señal para cuando se presione (ya sea clic o tecla Enter/Espacio)
	boton_reiniciar.pressed.connect(_on_button_pressed)

func _on_button_pressed():
	# Cambia "res://Nivel1.tscn" por la ruta real de tu nivel principal
	get_tree().change_scene_to_file("res://Nivel1.tscn")

# Opcional: Por si quieres que cualquier tecla reinicie el juego
func _input(event):	if event.is_action_pressed("ui_accept") and not boton_reiniciar.has_focus():
		_on_button_pressed()
