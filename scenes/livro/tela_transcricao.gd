extends CanvasLayer
## Transcrição de uma conversa que o Luka ouviu escondido, aberta pelo livro.
## Mesmo estilo da legenda. W/S rola o texto; E, Esc ou Tab volta para o livro.

signal fechada

@export var duracao_fade := 0.2
## Quantos pixels rola a cada toque em W/S.
@export var passo_rolagem := 12

var titulo := ""
var detalhe := ""
var falas: Array = []  # [{nome, cor (html), texto}]

var _pronto := false
var _estava_pausado := false

@onready var fundo: ColorRect = $Fundo
@onready var texto: RichTextLabel = %Texto


func _ready() -> void:
	_estava_pausado = get_tree().paused
	get_tree().paused = true
	%Titulo.text = titulo
	%Detalhe.text = detalhe
	%Detalhe.visible = detalhe != ""
	var linhas := PackedStringArray()
	for fala: Dictionary in falas:
		var dito: String = fala.get("texto", "")
		linhas.append("[color=#%s]%s:[/color] %s" % [
			fala.get("cor", "ffffff"), fala.get("nome", ""), dito.replace("[", "[lb]")])
	texto.text = "\n".join(linhas)
	_afinar_barra_de_rolagem()

	fundo.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(fundo, "modulate:a", 1.0, duracao_fade)
	tween.tween_callback(func() -> void: _pronto = true)


func _unhandled_input(event: InputEvent) -> void:
	if not _pronto:
		return
	if event.is_action_pressed("interagir") or event.is_action_pressed("ui_cancel") \
			or event.is_action_pressed("livro"):
		get_viewport().set_input_as_handled()
		_fechar()
	elif event.is_action_pressed("up", true):
		get_viewport().set_input_as_handled()
		texto.get_v_scroll_bar().value -= passo_rolagem
	elif event.is_action_pressed("down", true):
		get_viewport().set_input_as_handled()
		texto.get_v_scroll_bar().value += passo_rolagem


# A barra de rolagem padrão fica grossa demais em 320x180.
func _afinar_barra_de_rolagem() -> void:
	var barra := texto.get_v_scroll_bar()
	var trilho := StyleBoxFlat.new()
	trilho.bg_color = Color(0.14, 0.12, 0.19)
	var pegador := StyleBoxFlat.new()
	pegador.bg_color = Color(0.45, 0.41, 0.53)
	for estilo: StyleBoxFlat in [trilho, pegador]:
		estilo.content_margin_left = 1
		estilo.content_margin_right = 1
	barra.add_theme_stylebox_override("scroll", trilho)
	for nome in ["grabber", "grabber_highlight", "grabber_pressed"]:
		barra.add_theme_stylebox_override(nome, pegador)


func _fechar() -> void:
	_pronto = false
	var tween := create_tween()
	tween.tween_property(fundo, "modulate:a", 0.0, duracao_fade)
	await tween.finished
	get_tree().paused = _estava_pausado
	fechada.emit()
	queue_free()
