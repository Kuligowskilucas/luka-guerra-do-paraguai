extends CanvasLayer
## Tela de leitura de cartas e documentos. Pausa o jogo enquanto está aberta.
## Fecha com E (interagir) ou Esc.

signal fechada

@export var duracao_fade := 0.25

var titulo := ""
var texto := ""
var data := ""
var pensamento := ""
var pode_fechar := false
var _estava_pausado := false  # aberta pelo livro, o jogo continua pausado ao fechar

@onready var fundo: ColorRect = $Fundo
@onready var label_titulo: Label = %Titulo
@onready var label_texto: Label = %Texto
@onready var label_data: Label = %Data
@onready var caixa_pensamento: PanelContainer = %CaixaPensamento
@onready var label_pensamento: RichTextLabel = %Pensamento


func _ready() -> void:
	_estava_pausado = get_tree().paused
	get_tree().paused = true
	label_titulo.text = titulo
	label_texto.text = texto
	label_data.text = data
	label_pensamento.text = "[color=#f0c85a]Luka:[/color] " + pensamento
	caixa_pensamento.visible = pensamento != ""

	fundo.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(fundo, "modulate:a", 1.0, duracao_fade)
	tween.tween_callback(func(): pode_fechar = true)


func _unhandled_input(event: InputEvent) -> void:
	if not pode_fechar:
		return
	if event.is_action_pressed("interagir") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_fechar()


func _fechar() -> void:
	pode_fechar = false
	var tween := create_tween()
	tween.tween_property(fundo, "modulate:a", 0.0, duracao_fade)
	tween.tween_callback(_terminar)


func _terminar() -> void:
	get_tree().paused = _estava_pausado
	fechada.emit()
	queue_free()
