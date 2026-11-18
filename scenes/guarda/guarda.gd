extends CharacterBody2D

const TELA_CAPTURADO := preload("res://scenes/ui/tela_capturado.tscn")

@export var velocidade := 35.0
@export var espera := 1.0
@export var patrulha: Node2D
## Mensagem da tela de capturado quando ele pega o Luka.
@export var mensagem_captura := "O vigia te viu!"

@export_group("Visão")
## Até quantos pixels o guarda enxerga (1 tile = 32).
@export var alcance := 96.0
## Abertura total do cone de visão, em graus.
@export_range(10, 180) var angulo_visao := 70.0
## Desligado = o guarda pega o Luka no instante em que vê (para comparar nos testes).
@export var deteccao_gradual := true
## Segundos vendo o Luka na borda da visão até pegar. De pertinho, cai pela metade.
@export var tempo_deteccao := 0.8
## Quanto da desconfiança some por segundo quando o Luka sai da visão.
@export var esquecimento := 0.5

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
var suspeita := 0.0        # 0 = tranquilo, 1 = pegou
var vendo := false
var ultimo_visto := Vector2.ZERO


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
		vendo = true
		ultimo_visto = luka.global_position
		if not deteccao_gradual:
			suspeita = 1.0
		suspeita += delta * _velocidade_da_suspeita()
		if suspeita >= 1.0:
			_pegou_o_luka()
			return
		_parar()  # para e fica encarando enquanto desconfia
		_atualizar_balao()
		return

	if vendo:
		vendo = false
		# Viu bastante antes de perder: vai conferir onde o Luka estava
		if suspeita >= 0.5:
			ouvir_barulho(ultimo_visto, true)

	suspeita = maxf(0.0, suspeita - esquecimento * delta)

	match estado:
		Estado.PATRULHA:
			_patrulhar(delta)
		Estado.INVESTIGANDO:
			_investigar(delta)
		Estado.PROCURANDO:
			_procurar(delta)

	_atualizar_balao()


func _velocidade_da_suspeita() -> float:
	var distancia := global_position.distance_to(luka.global_position)
	var perto := 1.0 - clampf(distancia / alcance, 0.0, 1.0)  # 1 = colado, 0 = na borda
	return (1.0 + perto) / tempo_deteccao


func _atualizar_balao() -> void:
	var desconfiado := suspeita > 0.0 or estado != Estado.PATRULHA
	balao.visible = desconfiado
	# branco -> amarelo -> vermelho conforme a desconfiança sobe
	var nivel := maxf(suspeita, 0.4 if estado != Estado.PATRULHA else 0.0)
	balao.modulate = Color.WHITE.lerp(Color(1.0, 0.85, 0.2), minf(nivel * 2.0, 1.0)).lerp(Color(1.0, 0.25, 0.2), maxf(nivel * 2.0 - 1.0, 0.0))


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
## Também usado quando o guarda perde o Luka de vista (ignora a distância).
func ouvir_barulho(posicao: Vector2, ignorar_distancia := false) -> void:
	if viu:
		return
	if not ignorar_distancia and global_position.distance_to(posicao) > alcance_audicao:
		return
	estado = Estado.INVESTIGANDO
	ponto_barulho = posicao
	travado = 0.0
	tempo_parado = 0.0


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
	balao.text = "!"
	balao.modulate = Color(1.0, 0.25, 0.2)
	balao.visible = true
	velocity = Vector2.ZERO
	_animar(luka.global_position - global_position)  # vira para o Luka
	_parar()
	if get_tree().get_first_node_in_group("tela_capturado") == null:
		var tela := TELA_CAPTURADO.instantiate()
		tela.mensagem = mensagem_captura
		get_tree().current_scene.add_child(tela)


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
