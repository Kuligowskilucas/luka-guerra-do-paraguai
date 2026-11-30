extends Area2D
## Saída da fase. Quando o Luka sobe até o alto da escada, a fase termina.
## Fica em cima do tile da escada; o tamanho da área define o quanto ele precisa subir.
## Com "trancada", a escotilha lá em cima começa fechada e a saída só funciona depois
## de abrir(). No porão ela é trancada por cima: abre para os carvoeiros descerem
## (sem valer como saída), tranca de novo atrás deles e abre de vez quando eles sobem.

signal subiu
signal aberta
signal fechada
## O Luka chegou lá em cima com a escotilha trancada (toda vez que ele chega).
signal encontrou_trancada

const LEGENDA := preload("res://scenes/ui/legenda.tscn")
const SOM_ABRIR := preload("res://assets/sons/escotilha.wav")
const SOM_FECHAR := preload("res://assets/sons/ferrolho.wav")
const COR_LUKA := Color("f0c85a")

## Tela mostrada ao sair. Depois pode virar a próxima fase ou o fim da demo.
@export var tela_final: PackedScene = preload("res://scenes/ui/tela_fase_concluida.tscn")
## A escotilha começa fechada: subir até o alto não termina a fase.
@export var trancada := false
## O que o Luka pensa ao chegar lá em cima com a escotilha fechada (uma vez; volta a
## valer quando ela é trancada de novo). Vazio = não pensa nada.
@export var fala_trancada := "Trancada por cima."

@onready var tampa: Sprite2D = $Tampa
@onready var vao: Sprite2D = $Vao
@onready var luz: Sprite2D = $Luz
## Luz de verdade descendo a escada quando a escotilha abre (puxa o olho para a saída).
@onready var luz_entrando: PointLight2D = get_node_or_null("LuzEntrando")

var _concluida := false
var _avisou := false
## Aberta só para alguém descer: subir até o alto ainda não termina a fase.
var _liberada := true
var _forca_luz := 0.0
var _legenda: Node
var _aviso_id := 0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if luz_entrando:
		_forca_luz = luz_entrando.energy
	_mostrar_escotilha()


## Abre a escotilha. Animado = barulho e a luz entrando aos poucos.
## liberar = false: abre só para alguém descer. Subir até o alto ainda não termina a
## fase (quem está descendo daria de cara com o Luka); fechar() ou abrir() de novo
## com liberar resolve.
func abrir(animado := true, liberar := true) -> void:
	if not trancada:
		if liberar and not _liberada:
			_liberada = true
			_conferir_quem_esta_la()
		return
	trancada = false
	_liberada = liberar
	_mostrar_escotilha()
	if animado:
		_tocar(SOM_ABRIR)
		luz.modulate.a = 0.0
		var entrar := create_tween().set_parallel()
		entrar.tween_property(luz, "modulate:a", 1.0, 0.8)
		if luz_entrando:
			luz_entrando.energy = 0.0
			entrar.tween_property(luz_entrando, "energy", _forca_luz, 0.8)
	aberta.emit()
	_conferir_quem_esta_la()


## Tranca de novo: alguém lá em cima passou o ferrolho. A tampa bate e a luz some.
func fechar(animado := true) -> void:
	if trancada:
		return
	trancada = true
	_liberada = true
	_avisou = false  # chegando lá em cima de novo, ele pensa "Trancada por cima." outra vez
	if animado:
		_tocar(SOM_FECHAR)
	_mostrar_escotilha()
	fechada.emit()


func _mostrar_escotilha() -> void:
	tampa.visible = trancada
	vao.visible = not trancada
	luz.visible = not trancada
	if luz_entrando:
		luz_entrando.enabled = not trancada
		if not trancada:
			luz_entrando.energy = _forca_luz


func _tocar(som: AudioStream) -> void:
	var tocador := AudioStreamPlayer2D.new()
	tocador.stream = som
	add_child(tocador)
	tocador.finished.connect(tocador.queue_free)
	tocador.play()


## O Luka já estava lá em cima quando a saída passou a valer.
func _conferir_quem_esta_la() -> void:
	if trancada or not _liberada:
		return
	for corpo in get_overlapping_bodies():
		_on_body_entered(corpo)


func _on_body_entered(corpo: Node2D) -> void:
	if _concluida or not corpo.is_in_group("jogador"):
		return
	# Se o guarda pegou o Luka no mesmo instante, vale a captura
	if get_tree().get_first_node_in_group("tela_capturado"):
		return
	if trancada:
		_avisar_trancada()
		encontrou_trancada.emit()
		return
	if not _liberada:
		return  # tem gente descendo pela escotilha agora
	_concluida = true
	subiu.emit()
	get_tree().current_scene.add_child(tela_final.instantiate())


func _avisar_trancada() -> void:
	if _avisou or fala_trancada == "":
		return
	_avisou = true
	if _legenda == null:
		_legenda = LEGENDA.instantiate()
		add_child(_legenda)
	_aviso_id += 1
	var este := _aviso_id
	_legenda.mostrar("Luka", COR_LUKA, fala_trancada)
	await create_tween().tween_interval(2.5).finished
	if este == _aviso_id:
		_legenda.esconder()
