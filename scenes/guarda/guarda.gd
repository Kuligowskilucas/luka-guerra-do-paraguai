extends CharacterBody2D

@export var velocidade := 35.0
@export var espera := 1.0
@export var patrulha: Node2D
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var pontos: Array[Vector2] = []
var indice := 0
var tempo_parado := 0.0
var facing := "down"


func _ready() -> void:
	if patrulha:
		for filho in patrulha.get_children():
			if filho is Node2D:
				pontos.append(filho.global_position)
	if pontos.size() > 0:
		global_position = pontos[0]
		indice = 1 % pontos.size()


func _physics_process(delta: float) -> void:
	if pontos.size() < 2:
		_parar()
		return

	if tempo_parado > 0.0:
		tempo_parado -= delta
		_parar()
		return

	var alvo := pontos[indice]
	var ate_alvo := alvo - global_position

	if ate_alvo.length() <= velocidade * delta:
		global_position = alvo
		indice = (indice + 1) % pontos.size()
		tempo_parado = espera
		_parar()
		return

	velocity = ate_alvo.normalized() * velocidade
	move_and_slide()
	_animar(velocity)


func _parar() -> void:
	velocity = Vector2.ZERO
	sprite.animation = "walk_" + facing
	sprite.stop()
	sprite.frame = 0


func _animar(direcao: Vector2) -> void:
	if abs(direcao.x) > abs(direcao.y):
		facing = "right" if direcao.x > 0 else "left"
	else:
		facing = "down" if direcao.y > 0 else "up"
	sprite.play("walk_" + facing)
