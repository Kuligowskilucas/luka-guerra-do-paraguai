extends CharacterBody2D

const SPEED := 60.0
const TEXTURA_CARVAO := preload("res://assets/tilesets/porao_tileset.png")
const SEM_SOMBRA := preload("res://assets/luz/sem_sombra.tres")

## Distância máxima do arremesso do carvão, em pixels (1 tile = 32).
@export var alcance_jogada := 96.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var facing := "down"
var carvao_perto: Area2D = null   # carvão no chão ao alcance
var carvao_na_mao: Area2D = null  # carvão que o Luka está segurando
var carta_perto: Area2D = null   # carta no chão ao alcance
var icone_carvao: Sprite2D


func _ready() -> void:
	add_to_group("jogador")  # o guarda procura o Luka por esse grupo

	# Carvão pequeno em cima da cabeça enquanto o Luka segura um
	icone_carvao = Sprite2D.new()
	icone_carvao.texture = TEXTURA_CARVAO
	icone_carvao.region_enabled = true
	icone_carvao.region_rect = Rect2(170, 80, 14, 14)
	icone_carvao.position = Vector2(0, -22)
	icone_carvao.material = SEM_SOMBRA  # não escurece com o porão
	icone_carvao.visible = false
	add_child(icone_carvao)


func _physics_process(_delta: float) -> void:
	var direction := Input.get_vector("left", "right", "up", "down")
	velocity = direction * SPEED
	move_and_slide()
	_update_animation(direction)

	if Input.is_action_just_pressed("interagir"):
		if carta_perto:
			carta_perto.ler(self)
		elif carvao_na_mao:
			_jogar_carvao()
		elif carvao_perto:
			_pegar_carvao()


func _update_animation(direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		sprite.stop()
		sprite.frame = 0
		return

	if abs(direction.x) > abs(direction.y):
		facing = "right" if direction.x > 0 else "left"
	else:
		facing = "down" if direction.y > 0 else "up"

	sprite.play("walk_" + facing)


# --- Carvão --------------------------------------------------------------

func _direcao_do_olhar() -> Vector2:
	match facing:
		"up":
			return Vector2.UP
		"left":
			return Vector2.LEFT
		"right":
			return Vector2.RIGHT
		_:
			return Vector2.DOWN


func _pegar_carvao() -> void:
	carvao_na_mao = carvao_perto
	carvao_perto = null
	carvao_na_mao.pegar()
	icone_carvao.visible = true


func _jogar_carvao() -> void:
	var direcao := _direcao_do_olhar()
	var destino := global_position + direcao * alcance_jogada

	# Se tiver parede ou caixa no caminho, o carvão cai antes dela
	var consulta := PhysicsRayQueryParameters2D.create(global_position, destino)
	consulta.exclude = [get_rid()]
	var batida := get_world_2d().direct_space_state.intersect_ray(consulta)
	if not batida.is_empty():
		destino = batida.position - direcao * 8.0
		if global_position.distance_to(destino) < 8.0:
			destino = global_position

	carvao_na_mao.jogar(global_position, destino)
	carvao_na_mao = null
	icone_carvao.visible = false
