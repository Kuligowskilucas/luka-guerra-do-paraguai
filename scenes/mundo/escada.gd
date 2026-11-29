extends Area2D
## Saída da fase. Quando o Luka sobe até o alto da escada, a fase termina.
## Fica em cima do tile da escada; o tamanho da área define o quanto ele precisa subir.
## Com "trancada", a escotilha lá em cima começa fechada e a saída só funciona depois
## de abrir() (no porão, ela abre quando os carvoeiros descem).

signal subiu
signal aberta

const LEGENDA := preload("res://scenes/ui/legenda.tscn")
const SOM_ABRIR := preload("res://assets/sons/escotilha.wav")
const COR_LUKA := Color("f0c85a")

## Tela mostrada ao sair. Depois pode virar a próxima fase ou o fim da demo.
@export var tela_final: PackedScene = preload("res://scenes/ui/tela_fase_concluida.tscn")
## A escotilha começa fechada: subir até o alto não termina a fase.
@export var trancada := false
## O que o Luka pensa ao chegar lá em cima com a escotilha fechada (só na primeira
## vez). Vazio = não pensa nada.
@export var fala_trancada := "Trancada por cima."

@onready var tampa: Sprite2D = $Tampa
@onready var vao: Sprite2D = $Vao
@onready var luz: Sprite2D = $Luz
## Luz de verdade descendo a escada quando a escotilha abre (puxa o olho para a saída).
@onready var luz_entrando: PointLight2D = get_node_or_null("LuzEntrando")

var _concluida := false
var _avisou := false
var _legenda: Node


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_mostrar_escotilha()


## Abre a escotilha. Animado = barulho e a luz entrando aos poucos.
func abrir(animado := true) -> void:
	if not trancada:
		return
	trancada = false
	_mostrar_escotilha()
	if animado:
		var som := AudioStreamPlayer2D.new()
		som.stream = SOM_ABRIR
		add_child(som)
		som.play()
		luz.modulate.a = 0.0
		var entrar := create_tween().set_parallel()
		entrar.tween_property(luz, "modulate:a", 1.0, 0.8)
		if luz_entrando:
			var forca := luz_entrando.energy
			luz_entrando.energy = 0.0
			entrar.tween_property(luz_entrando, "energy", forca, 0.8)
	aberta.emit()
	for corpo in get_overlapping_bodies():  # o Luka já estava lá em cima
		_on_body_entered(corpo)


func _mostrar_escotilha() -> void:
	tampa.visible = trancada
	vao.visible = not trancada
	luz.visible = not trancada
	if luz_entrando:
		luz_entrando.enabled = not trancada


func _on_body_entered(corpo: Node2D) -> void:
	if _concluida or not corpo.is_in_group("jogador"):
		return
	# Se o guarda pegou o Luka no mesmo instante, vale a captura
	if get_tree().get_first_node_in_group("tela_capturado"):
		return
	if trancada:
		_avisar_trancada()
		return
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
	_legenda.mostrar("Luka", COR_LUKA, fala_trancada)
	await create_tween().tween_interval(2.5).finished
	_legenda.esconder()
