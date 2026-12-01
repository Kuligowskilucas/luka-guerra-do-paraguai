extends Node2D
## Abertura: o quarto do Luka, de noite, véspera da prova de história.
## Ele mexe na mochila e acha um livro que não é dele; senta na escrivaninha, começa
## a ler o capítulo da guerra, a tinta some e o livro puxa ele para o porão.
## Jogável e curta: ensina a andar e o E num lugar seguro, antes do vigia.
## As falas são rascunho do Claude (30/11): dá para reescrever no Inspetor.

const LEGENDA := preload("res://scenes/ui/legenda.tscn")
const TELA_LEITURA := preload("res://scenes/abertura/tela_leitura.tscn")
const PASSAGEM := preload("res://scenes/abertura/passagem.gd")
const ICONE_LIVRO := preload("res://assets/sprites/quarto/livro.png")
const SEM_SOMBRA := preload("res://assets/luz/sem_sombra.tres")
const COR_LUKA := Color("f0c85a")

@export var luka: CharacterBody2D
@export var mochila: Area2D
@export var celular: Area2D
@export var mesa: Area2D
## Onde o Luka fica sentado para ler (na cadeira, de costas para a câmera).
@export var lugar_sentado: Node2D
## Cena que vem depois do livro.
@export_file("*.tscn") var proxima_cena := "res://scenes/porao/porao.tscn"

@export_group("Falas")
@export var fala_comeco := "Prova de história amanhã... bora estudar."
@export var fala_procurando := "Cadê meu livro de história..."
@export var fala_livro_estranho := "Pera... esse livro não é meu."
@export var fala_celular := "47 mensagens no grupo da sala. Depois eu vejo."
@export var fala_abrindo := "\"Capítulo 1: O estopim\"... pelo menos é curto."
@export var fala_sumindo := "Ué... a tinta tá sumindo?"
@export var fala_puxando := "Pera, pera, pera—!"
## Segundos que cada fala fica na tela.
@export var tempo_fala := 2.4

var _legenda: Node
var _fala_id := 0
var _icone_livro: Sprite2D


func _ready() -> void:
	Livro.zerar()  # o jogo começa aqui: livro em branco
	_legenda = LEGENDA.instantiate()
	add_child(_legenda)
	_legenda.layer = 11  # por cima da tela de leitura também

	_icone_livro = Sprite2D.new()
	_icone_livro.texture = ICONE_LIVRO
	_icone_livro.position = Vector2(0, -24)
	_icone_livro.material = SEM_SOMBRA
	_icone_livro.visible = false
	luka.add_child(_icone_livro)

	mesa.ativo = false  # só depois de achar o livro
	mochila.usado.connect(_abriu_mochila)
	celular.usado.connect(_olhou_celular)
	mesa.usado.connect(_sentou)

	await _esperar(0.8)
	_falar(fala_comeco)


# Aqui o Tab não abre o livro do jogo: o Luka ainda nem achou o livro.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("livro"):
		get_viewport().set_input_as_handled()


func _abriu_mochila() -> void:
	mochila.ativo = false
	var sprite := mochila.get_node_or_null("Sprite2D") as Sprite2D
	if sprite:
		sprite.frame = 1  # aberta
	await _falar(fala_procurando)
	_icone_livro.visible = true
	await _falar(fala_livro_estranho)
	mesa.ativo = true


func _olhou_celular() -> void:
	celular.ativo = false  # uma vez só
	_falar(fala_celular)


func _sentou() -> void:
	mesa.ativo = false
	mochila.ativo = false
	celular.ativo = false
	_icone_livro.visible = false
	luka.set_physics_process(false)
	luka.velocity = Vector2.ZERO
	if lugar_sentado:
		luka.global_position = lugar_sentado.global_position
	var sprite := luka.get_node("AnimatedSprite2D") as AnimatedSprite2D
	sprite.animation = &"walk_up"
	sprite.stop()
	sprite.frame = 0

	var tela := TELA_LEITURA.instantiate()
	tela.sumindo.connect(func() -> void: _falar(fala_sumindo))
	tela.puxando.connect(func() -> void: _falar(fala_puxando, 1.0))
	tela.acabou.connect(_ir_para_o_porao)
	add_child(tela)
	await _esperar(0.5)
	_falar(fala_abrindo, 3.0)


func _ir_para_o_porao() -> void:
	_legenda.esconder()
	PASSAGEM.new().atravessar(get_tree(), proxima_cena)


## Mostra uma fala do Luka embaixo da tela e espera ela sair.
func _falar(texto: String, tempo := -1.0) -> void:
	if texto.strip_edges() == "":
		return
	_fala_id += 1
	var esta := _fala_id
	_legenda.mostrar("Luka", COR_LUKA, texto.strip_edges())
	await _esperar(tempo_fala if tempo < 0.0 else tempo)
	if esta == _fala_id:
		_legenda.esconder()


## Espera presa ao nó: se a cena trocar no meio, ela some junto (sem erro).
func _esperar(segundos: float) -> void:
	await create_tween().tween_interval(segundos).finished
