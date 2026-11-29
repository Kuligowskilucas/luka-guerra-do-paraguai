extends CharacterBody2D

const TELA_CAPTURADO := preload("res://scenes/ui/tela_capturado.tscn")
const LEGENDA := preload("res://scenes/ui/legenda.tscn")
const SEM_SOMBRA := preload("res://assets/luz/sem_sombra.tres")

@export var velocidade := 35.0
## Nó com os pontos da patrulha, na ordem em que ele anda.
## A pausa de cada ponto fica no próprio ponto (scenes/guarda/ponto_patrulha.gd).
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

@export_group("Fala")
## Nome e cor do vigia na legenda quando ele fala (o "Quem tá aí?!").
@export var nome_fala := "Vigia"
@export var cor_fala := Color(0.55, 0.72, 0.95)

enum Estado { PATRULHA, INVESTIGANDO, PROCURANDO }

## Onde fica a mão do lampião para cada lado que ele olha (o fuzil fica na outra).
const MAO_LAMPIAO := {"down": Vector2(6, 3), "up": Vector2(-7, 3), "left": Vector2(-3, 4), "right": Vector2(3, 4)}

## Parado nos pontos, ele gira no sentido do relógio.
const GIRO := ["up", "right", "down", "left"]
## Segurança: tentando andar sem sair do lugar por mais que isso, ele desiste do alvo.
## Com a navegação quase não deve acontecer.
const TEMPO_TRAVADO := 1.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var agente: NavigationAgent2D = $NavigationAgent2D
## Lampião na mão: ilumina em volta dele sem mostrar para onde olha (item 5, 24/11).
@onready var lampiao: Node2D = get_node_or_null("Lampiao")

var pontos: Array[Vector2] = []
var pausas: Array[float] = []
var indice := 0              # ponto para onde ele vai (ou onde está parado)
var pausa_total := 0.0       # duração da pausa atual
var pausa_restante := 0.0    # quanto falta da pausa atual
var olhar_da_pausa := "down" # para onde ele olhava quando chegou no ponto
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
var _legenda: Node
var _balanco := 0.0


func _ready() -> void:
	add_to_group("guardas")
	luka = get_tree().get_first_node_in_group("jogador")
	# Linha do caminho dele só com Depurar → Navegação Visível (senão entrega a rota)
	agente.debug_enabled = get_tree().debug_navigation_hint
	_criar_balao()
	if patrulha:
		for filho in patrulha.get_children():
			if filho is Node2D:
				pontos.append(filho.global_position)
				pausas.append(float(filho.get("pausa")) if "pausa" in filho else 0.0)
	if pontos.size() > 0:
		# Começa no primeiro ponto, fazendo a pausa dele
		global_position = pontos[0]
		indice = 0
		_chegou_no_ponto()


func _physics_process(delta: float) -> void:
	_balancar_lampiao(delta)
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
	if pontos.is_empty():
		_parar()
		return

	if pausa_restante > 0.0:
		pausa_restante -= delta
		_olhar_em_volta()
		_parar()
		if pausa_restante <= 0.0:
			_proximo_ponto()
		return

	if _andar(velocidade, delta):
		_chegou_no_ponto()


## Começa (ou recomeça) a patrulha num outro ponto (0 = primeiro), fazendo a pausa dele.
func comecar_no_ponto(i: int) -> void:
	if pontos.is_empty():
		return
	indice = clampi(i, 0, pontos.size() - 1)
	global_position = pontos[indice]
	estado = Estado.PATRULHA
	_chegou_no_ponto()


## Mostra uma fala do vigia embaixo da tela por alguns segundos.
func gritar(texto: String, duracao := 2.5) -> void:
	if _legenda == null:
		_legenda = LEGENDA.instantiate()
		add_child(_legenda)
	_legenda.mostrar(nome_fala, cor_fala, texto)
	await create_tween().tween_interval(duracao).finished
	_legenda.esconder()


func _chegou_no_ponto() -> void:
	var pausa := pausas[indice]
	if pausa > 0.0:
		pausa_total = pausa
		pausa_restante = pausa
		olhar_da_pausa = facing
		_parar()
	else:
		_proximo_ponto()


func _proximo_ponto() -> void:
	pausa_restante = 0.0
	if pontos.size() > 1:
		indice = (indice + 1) % pontos.size()
	_ir_para(pontos[indice])


## A pausa é dividida em 4: ele olha para cada lado uma vez, girando no sentido
## do relógio a partir de onde chegou olhando.
func _olhar_em_volta() -> void:
	var decorrido := pausa_total - pausa_restante
	var passo := mini(int(decorrido / (pausa_total / 4.0)), 3)
	var inicio := maxi(GIRO.find(olhar_da_pausa), 0)
	facing = GIRO[(inicio + passo) % GIRO.size()]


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
	pausa_restante = 0.0  # se estava parado num ponto, refaz a pausa quando voltar
	_ir_para(posicao)


func _investigar(delta: float) -> void:
	# Chegou (ou o mais perto que dá para chegar): olha em volta dali
	if _andar(velocidade_investigando, delta):
		estado = Estado.PROCURANDO
		tempo_estado = tempo_procurando
		_parar()


func _procurar(delta: float) -> void:
	tempo_estado -= delta
	var direcoes := ["left", "right", "down", "up"]
	var passo := int((tempo_procurando - tempo_estado) / 0.7)
	facing = direcoes[passo % direcoes.size()]
	_parar()

	if tempo_estado <= 0.0:
		estado = Estado.PATRULHA
		if not pontos.is_empty():
			_ir_para(pontos[indice])  # volta para o ponto para onde ia


func _criar_balao() -> void:
	balao = Label.new()
	balao.text = "?"
	balao.add_theme_font_size_override("font_size", 12)
	balao.add_theme_color_override("font_outline_color", Color.BLACK)
	balao.add_theme_constant_override("outline_size", 3)
	balao.position = Vector2(-3, -34)
	balao.material = SEM_SOMBRA  # o "?" não escurece com o porão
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


# --- Navegação -----------------------------------------------------------

func _ir_para(alvo: Vector2) -> void:
	agente.target_position = alvo
	travado = 0.0


## Anda um passo pelo caminho da navegação, desviando das caixas.
## Devolve true quando chegou (ou quando desistiu por estar travado).
func _andar(vel: float, delta: float) -> bool:
	if agente.is_navigation_finished():
		_parar()
		return true

	var proximo := agente.get_next_path_position()
	if agente.get_current_navigation_path().is_empty():
		# Fase sem malha de navegação (ou ainda carregando): vai em linha reta
		proximo = agente.target_position
		if global_position.distance_to(proximo) <= agente.target_desired_distance:
			_parar()
			return true

	var direcao := global_position.direction_to(proximo)
	var antes := global_position
	velocity = direcao * vel
	move_and_slide()
	if direcao != Vector2.ZERO:
		_animar(direcao)

	if global_position.distance_to(antes) < vel * delta * 0.3:
		travado += delta
		if travado >= TEMPO_TRAVADO:
			travado = 0.0
			_parar()
			return true
	else:
		travado = 0.0
	return false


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


## O lampião vai na mão do lado sem o fuzil e balança enquanto ele anda.
func _balancar_lampiao(delta: float) -> void:
	if lampiao == null:
		return
	lampiao.position = MAO_LAMPIAO.get(facing, MAO_LAMPIAO["down"])
	if velocity.length() > 1.0:
		_balanco += delta * 9.0
		lampiao.rotation = sin(_balanco) * 0.3
	else:
		lampiao.rotation = lerpf(lampiao.rotation, 0.0, minf(delta * 6.0, 1.0))
