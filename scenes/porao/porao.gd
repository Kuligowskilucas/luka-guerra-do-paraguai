extends Node2D
## O porão em 3 atos:
## 1. Aprender: o Luka cai no cantinho, do lado do baú do coronel, e o vigia vem ver
##    o barulho. A carta está ali no chão. Ele atravessa o porão até a escotilha:
##    trancada por cima.
## 2. Pressão: logo depois vêm vozes lá em cima e a escotilha abre: o Bento e o Quim
##    descem para buscar carvão no monte perto da escada e, lá embaixo, mandam trancar
##    de novo. A conversa anda sozinha: o Luka ouve se quiser, desviando do vigia
##    (desde 02/12 ela é opcional; quem ouvir uns 80% ganha a anotação do livro).
## 3. Prova final: acabada a conversa, eles pedem para abrir, sobem e deixam a
##    escotilha aberta (vão voltar). É só chegar na escada.
## Os carvoeiros só descem com a carta lida e a escotilha achada trancada, numa ordem
## ou na outra; assim a ordem carta → conversa não muda.
## Quem diz em que ato a fase está é o livro: carvoeiros chamados = ato 2; conversa
## acabada (ouvida ou não) = ato 3. Ser pego não desfaz o que o mundo já fez; só o Luka volta para o
## começo do ato e o vigia para a patrulha (regra "o livro nunca esquece").

const SOM_QUEDA := preload("res://assets/sons/queda.wav")
const LEGENDA := preload("res://scenes/ui/legenda.tscn")
const CHAVE_QUEDA := "porao_caiu"
const CHAVE_CONVERSA := "porao_conversa"
const CHAVE_TRANCADA := "porao_achou_trancada"
const CHAVE_CARVOEIROS := "porao_carvoeiros_desceram"
const CHAVE_ACABOU := "porao_conversa_acabou"
const CHAVE_OUVIDAS := "porao_falas_ouvidas"

@export var luka: CharacterBody2D
@export var guarda: CharacterBody2D
@export var carta: Area2D
@export var conversa: Node2D
@export var escada: Area2D
## Onde o Luka recomeça se for pego no ato 2. Desde 03/12, no cantinho da queda:
## a conversa agora fica perto da escada, e recomeçar lá viraria atalho.
## Vazio = onde o Luka está na cena (também o cantinho).
@export var recomeco_ato_2: Node2D

@export_group("Queda")
## Onde a caixa tomba quando o Luka despenca no porão (o vigia vem ver).
@export var barulho_queda: Node2D
## Garrafa que rola das caixas com a queda (e fica caída depois).
@export var garrafa: Sprite2D
## Ponto da patrulha onde o vigia está quando o Luka cai (1 = primeiro ponto).
@export var ponto_do_vigia := 4
## O que o vigia grita quando ouve a queda.
@export var grito := "Quem tá aí?!"
## A queda só acontece na primeira vez. Depois de ser pego, o Luka já começa no
## cantinho, sem barulho, e o vigia na patrulha. Desligado = toda vez.
@export var queda_so_na_primeira_vez := true

@export_group("Carvoeiros")
## Quem fala com o pessoal lá de cima (o nome e a cor da legenda vêm dele).
@export var carvoeiro_que_fala: Node2D
## Marcador do pé da escada: quando os dois passam dele, já desceram e mandam trancar.
@export var pe_da_escada: Node2D
## O que ele diz lá em cima, antes de abrirem a escotilha.
@export var fala_descendo := "Abre aí, que a gente vai descer pra buscar carvão!"
## O que ele grita lá de baixo para trancarem de novo.
@export var fala_trancar := "Pode trancar! A gente bate quando acabar."
## O que ele grita quando a conversa acaba e os dois vão subir.
@export var fala_subindo := "Ô de cima! Pode abrir e deixa aberto, que a gente já volta!"
## Segundos entre o Luka achar a escotilha trancada e as vozes lá em cima
## (dá tempo de ler o "Trancada por cima.").
@export var espera_vozes := 2.6
## Segundos entre as vozes e a escotilha abrir: o tempo de sair da escada e se esconder.
@export var espera_abrir := 2.4
## Segundos com a escotilha aberta até o primeiro aparecer lá em cima.
@export var espera_descer := 1.0
## Segundos que cada grito fica na legenda.
@export var tempo_grito := 2.8

var _chamados := false
var _legenda: Node
var _grito_id := 0


func _ready() -> void:
	_legenda = LEGENDA.instantiate()
	add_child(_legenda)
	conversa.avancou.connect(_conversa_avancou)
	conversa.ouviu.connect(_conversa_ouviu)
	conversa.acabou.connect(_conversa_acabou)
	if Livro.lembrado(CHAVE_ACABOU, false) or Livro.foi_descoberto("conversa"):
		conversa.ja_acabou()  # ato 3: eles já subiram e deixaram a escotilha aberta
		escada.abrir(false)
	elif Livro.lembrado(CHAVE_CARVOEIROS, false):
		# ato 2: eles já estão lá embaixo e a escotilha, trancada atrás deles
		_chamados = true
		conversa.comecar_do(Livro.lembrado(CHAVE_CONVERSA, 0), Livro.lembrado(CHAVE_OUVIDAS, []))
		if recomeco_ato_2:
			_colocar_luka(recomeco_ato_2.global_position)
	else:
		carta.lida.connect(_talvez_chamar_carvoeiros)  # ato 1
		escada.encontrou_trancada.connect(_achou_trancada)

	var ja_caiu: bool = Livro.lembrado(CHAVE_QUEDA, false)
	if ja_caiu and queda_so_na_primeira_vez:
		garrafa.visible = true  # caída desde a primeira vez
	else:
		_queda()


func _colocar_luka(posicao: Vector2) -> void:
	luka.global_position = posicao
	var camera := luka.get_node_or_null("Camera2D") as Camera2D
	if camera:
		camera.reset_smoothing()  # sem a câmera atravessar o porão


func _conversa_avancou(indice: int) -> void:
	Livro.lembrar(CHAVE_CONVERSA, indice)


## O livro nunca esquece: as falas ouvidas continuam valendo depois de ser pego.
func _conversa_ouviu(indice: int) -> void:
	var lista: Array = Livro.lembrado(CHAVE_OUVIDAS, []).duplicate()
	if not lista.has(indice):
		lista.append(indice)
	Livro.lembrar(CHAVE_OUVIDAS, lista)


# --- Carvoeiros --------------------------------------------------------

func _achou_trancada() -> void:
	Livro.lembrar(CHAVE_TRANCADA, true)
	_talvez_chamar_carvoeiros()


## Os carvoeiros descem quando o Luka já leu a carta e já achou a escotilha trancada.
func _talvez_chamar_carvoeiros() -> void:
	if _chamados:
		return
	if not Livro.foi_descoberto("carta") or not Livro.lembrado(CHAVE_TRANCADA, false):
		return
	_chamados = true
	Livro.lembrar(CHAVE_CARVOEIROS, true)  # pego daqui para frente, já está no ato 2
	_carvoeiros_descem()


func _carvoeiros_descem() -> void:
	await _esperar(espera_vozes)
	_gritar(fala_descendo)
	await _esperar(espera_abrir)
	escada.abrir(true, false)  # barulho e luz lá em cima; ainda não é saída: tem gente descendo
	await _esperar(espera_descer)
	conversa.chegar()
	await _os_dois_desceram()
	_gritar(fala_trancar)
	await _esperar(0.8)
	escada.fechar()  # o ferrolho de novo: só abre quando eles pedirem


## Espera os carvoeiros aparecerem lá em cima e passarem do pé da escada.
func _os_dois_desceram() -> void:
	var limite := 96.0
	if pe_da_escada:
		limite = pe_da_escada.global_position.y + 6.0
	var paciencia := 20.0  # segurança: se algo travar no caminho, tranca do mesmo jeito
	while paciencia > 0.0:
		var todos := true
		for npc in conversa.get_children():
			if npc.has_method("atualizar_visao"):
				if not npc.visible or npc.global_position.y < limite:
					todos = false
		if todos:
			return
		await _esperar(0.1)
		paciencia -= 0.1


## A conversa acabou, com o Luka ouvindo ou não: eles pedem para abrir e a escotilha
## fica aberta (ato 3).
func _conversa_acabou() -> void:
	Livro.lembrar(CHAVE_ACABOU, true)
	_gritar(fala_subindo)
	await _esperar(1.2)
	escada.abrir()  # agora vale: subir até o alto termina a fase


func _gritar(texto: String) -> void:
	if texto.strip_edges() == "":
		return
	var nome := "Bento"
	var cor := Color(0.89, 0.66, 0.44)
	if carvoeiro_que_fala:
		nome = carvoeiro_que_fala.nome
		cor = carvoeiro_que_fala.cor_nome
	_grito_id += 1
	var este := _grito_id
	_legenda.mostrar(nome, cor, texto.strip_edges())
	await _esperar(tempo_grito)
	if este == _grito_id:
		_legenda.esconder()


## Espera presa ao nó: se a fase recarregar no meio, ela some junto (sem erro).
func _esperar(segundos: float) -> void:
	await create_tween().tween_interval(segundos).finished


# --- Queda -------------------------------------------------------------

func _queda() -> void:
	Livro.lembrar(CHAVE_QUEDA, true)
	guarda.comecar_no_ponto(ponto_do_vigia - 1)

	# O Luka despenca do alto no cantinho
	var sprite := luka.get_node("AnimatedSprite2D") as Node2D
	sprite.position.y = -48.0
	var cair := create_tween()
	cair.tween_property(sprite, "position:y", 0.0, 0.28) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await cair.finished

	var som := AudioStreamPlayer2D.new()
	som.stream = SOM_QUEDA
	add_child(som)
	som.global_position = barulho_queda.global_position
	som.play()
	_garrafa_rola()
	guarda.ouvir_barulho(barulho_queda.global_position)
	await _esperar(0.35)
	guarda.gritar(grito)


func _garrafa_rola() -> void:
	var fim := garrafa.position
	var giro := garrafa.rotation
	garrafa.position = fim + Vector2(-4, 20)  # em cima da pilha de caixas
	garrafa.rotation = 0.0
	garrafa.visible = true
	var rolar := create_tween().set_parallel()
	rolar.tween_property(garrafa, "position:x", fim.x, 0.45)
	rolar.tween_property(garrafa, "position:y", fim.y, 0.45) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	rolar.tween_property(garrafa, "rotation", giro, 0.45)
