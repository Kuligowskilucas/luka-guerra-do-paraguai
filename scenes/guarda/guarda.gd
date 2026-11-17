extends CharacterBody2D

const TELA_CAPTURADO := preload("res://scenes/ui/tela_capturado.tscn")

@export var velocidade := 35.0
@export var espera := 1.0
@export var patrulha: Node2D

@export_group("Visão")
## Até quantos pixels o guarda enxerga (1 tile = 32).
@export var alcance := 96.0
## Abertura total do cone de visão, em graus.
@export_range(10, 180) var angulo_visao := 70.0

@export_group("Audição")
## Até quantos pixels o guarda ouve um barulho (atravessa paredes).
@export var alcance_audicao := 160.0
## Velocidade indo até o barulho.
@export var velocidade_investigando := 45.0
## Segundos olhando em volta no lugar do barulho antes de voltar à patrulha.
@export var tempo_procurando := 2.5

enum Estado { PATRULHA, INVESTIGANDO, PROCURANDO }

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var pontos: Array[Vector2] = []
var indice := 0
var tempo_parado := 0.0
var facing := "down"
var luka: CharacterBody2D
var viu := false
var estado := Estado.PATRULHA
var ponto_barulho := Vector2.ZERO
var tempo_estado := 0.0
var travado := 0.0
var balao: Label


func _ready() -> void:
	add_to_group("guardas")
	luka = get_tree().get_first_node_in_group("jogador")
	_criar_balao()
	if patrulha:
		for filho in patrulha.get_children():
			if filho is Node2D:
				pontos.append(filho.global_position)
	if pontos.size() > 0:
		global_position = pontos[0]
		indice = 1 % pontos.size()


func _physics_process(delta: float) -> void:
	if viu:
		return

	if _consegue_ver_luka():
		_pegou_o_luka()
		return

	match estado:
		Estado.PATRULHA:
			_patrulhar(delta)
		Estado.INVESTIGANDO:
			_investigar(delta)
		Estado.PROCURANDO:
			_procurar(delta)


# --- Patrulha ------------------------------------------------------------

func _patrulhar(delta: float) -> void:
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


# --- Barulho -------------------------------------------------------------

## Chamado pelo carvão quando cai no chão.
func ouvir_barulho(posicao: Vector2) -> void:
	if viu or global_position.distance_to(posicao) > alcance_audicao:
		return
	estado = Estado.INVESTIGANDO
	ponto_barulho = posicao
	travado = 0.0
	tempo_parado = 0.0
	balao.visible = true


func _investigar(delta: float) -> void:
	var ate_barulho := ponto_barulho - global_position

	# Chegou, ou ficou preso numa caixa no caminho: olha em volta dali mesmo
	if ate_barulho.length() < 10.0 or travado > 0.5:
		estado = Estado.PROCURANDO
		tempo_estado = tempo_procurando
		_parar()
		return

	var antes := global_position
	velocity = ate_barulho.normalized() * velocidade_investigando
	move_and_slide()
	_animar(velocity)

	if global_position.distance_to(antes) < velocidade_investigando * delta * 0.3:
		travado += delta
	else:
		travado = 0.0


func _procurar(delta: float) -> void:
	tempo_estado -= delta
	var direcoes := ["left", "right", "down", "up"]
	var passo := int((tempo_procurando - tempo_estado) / 0.7)
	facing = direcoes[passo % direcoes.size()]
	_parar()

	if tempo_estado <= 0.0:
		estado = Estado.PATRULHA
		balao.visible = false


func _criar_balao() -> void:
	balao = Label.new()
	balao.text = "?"
	balao.add_theme_font_size_override("font_size", 12)
	balao.add_theme_color_override("font_outline_color", Color.BLACK)
	balao.add_theme_constant_override("outline_size", 3)
	balao.position = Vector2(-3, -34)
	balao.visible = false
	add_child(balao)


# --- Visão ---------------------------------------------------------------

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


func _consegue_ver_luka() -> bool:
	if luka == null:
		luka = get_tree().get_first_node_in_group("jogador")
		if luka == null:
			return false

	var ate_luka := luka.global_position - global_position

	# 1. Longe demais?
	if ate_luka.length() > alcance:
		return false

	# 2. Fora do cone (atrás ou do lado)?
	var angulo := rad_to_deg(abs(_direcao_do_olhar().angle_to(ate_luka)))
	if angulo > angulo_visao / 2.0:
		return false

	# 3. Tem parede ou caixa no meio?
	var consulta := PhysicsRayQueryParameters2D.create(global_position, luka.global_position)
	consulta.exclude = [get_rid(), luka.get_rid()]
	var batida := get_world_2d().direct_space_state.intersect_ray(consulta)
	return batida.is_empty()


func _pegou_o_luka() -> void:
	viu = true
	balao.visible = false
	velocity = Vector2.ZERO
	_animar(luka.global_position - global_position)  # vira para o Luka
	_parar()
	if get_tree().get_first_node_in_group("tela_capturado") == null:
		get_tree().current_scene.add_child(TELA_CAPTURADO.instantiate())


# --- Animação ------------------------------------------------------------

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
