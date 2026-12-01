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
const SOM_PASSOS := preload("res://assets/sons/passos_conves.wav")
const COR_LUKA := Color("f0c85a")

## Tela mostrada ao sair. Depois pode virar a próxima fase ou o fim da demo.
@export var tela_final: PackedScene = preload("res://scenes/ui/tela_fase_concluida.tscn")
## A escotilha começa fechada: subir até o alto não termina a fase.
@export var trancada := false
## O que o Luka pensa ao chegar lá em cima com a escotilha fechada (uma vez; volta a
## valer quando ela é trancada de novo). Vazio = não pensa nada.
@export var fala_trancada := "Trancada por cima."

@export_group("Frestas")
## Com a escotilha fechada, escapa luz pelas frestas da tampa e, de vez em quando,
## alguém anda no convés lá em cima (passos e a sombra passando pela fresta).
## É o que puxa o olho para a saída sem seta nenhuma (teste de 30/11). Desligar
## para comparar.
@export var frestas := true
## Intervalo entre uma passada e outra, em segundos (sorteado entre os dois).
@export var intervalo_passos := Vector2(10.0, 18.0)
## Primeira passada, em segundos depois da fase abrir.
@export var primeira_passada := 6.0
@export var volume_passos_db := -4.0

@onready var tampa: Sprite2D = $Tampa
@onready var vao: Sprite2D = $Vao
@onready var luz: Sprite2D = $Luz
## Luz de verdade descendo a escada quando a escotilha abre (puxa o olho para a saída).
@onready var luz_entrando: PointLight2D = get_node_or_null("LuzEntrando")
@onready var sprite_frestas: Sprite2D = get_node_or_null("Frestas")
@onready var luz_frestas: PointLight2D = get_node_or_null("LuzFrestas")

var _concluida := false
var _avisou := false
## Aberta só para alguém descer: subir até o alto ainda não termina a fase.
var _liberada := true
var _forca_luz := 0.0
var _legenda: Node
var _aviso_id := 0
var _proxima_passada := 0.0
var _forca_frestas := 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if luz_entrando:
		_forca_luz = luz_entrando.energy
	if luz_frestas:
		_forca_frestas = luz_frestas.energy
	_proxima_passada = primeira_passada
	_mostrar_escotilha()


func _process(delta: float) -> void:
	if not (trancada and frestas and sprite_frestas):
		return
	_proxima_passada -= delta
	if _proxima_passada <= 0.0:
		_proxima_passada = randf_range(intervalo_passos.x, intervalo_passos.y)
		_passada_no_conves()


## Alguém atravessa o convés por cima da escotilha: passos abafados e a sombra
## tapando a luz das frestas a cada passo.
func _passada_no_conves() -> void:
	var tocador := AudioStreamPlayer2D.new()
	tocador.stream = SOM_PASSOS
	tocador.volume_db = volume_passos_db
	tocador.max_distance = 700.0
	add_child(tocador)
	tocador.finished.connect(tocador.queue_free)
	tocador.play()
	var sombra := create_tween()
	sombra.tween_interval(0.08)
	for i in 4:
		sombra.tween_callback(_sombra_nas_frestas.bind(0.3 if i in [1, 2] else 0.6))
		sombra.tween_interval(0.16)
		sombra.tween_callback(_sombra_nas_frestas.bind(1.0))
		sombra.tween_interval(0.32)


func _sombra_nas_frestas(claridade: float) -> void:
	if not trancada:
		return
	sprite_frestas.modulate.a = claridade
	if luz_frestas:
		luz_frestas.energy = _forca_frestas * claridade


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
	var com_frestas := trancada and frestas
	if sprite_frestas:
		sprite_frestas.visible = com_frestas
		sprite_frestas.modulate.a = 1.0
	if luz_frestas:
		luz_frestas.enabled = com_frestas
		luz_frestas.energy = _forca_frestas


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
