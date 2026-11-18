extends CanvasLayer
## Tela do livro de história do Luka. Abre com Tab (ver livro.gd) e pausa o jogo.
## Os trechos do capítulo enchem a página da esquerda e continuam na da direita.
## Na direita ficam as fontes: W/S escolhe, E relê, Tab ou Esc fecha.

signal fechado

const TRECHO := preload("res://scenes/livro/trecho_view.gd")
const TELA_CARTA := preload("res://scenes/ui/tela_carta.tscn")
const TELA_TRANSCRICAO := preload("res://scenes/livro/tela_transcricao.tscn")
const FONTE_UI := preload("res://assets/fontes/nunito_semibold.ttf")

const COR_NOME := Color("2e2823")
const COR_DETALHE := Color("7a6c58")
const COR_FANTASMA := Color("d8cdb2")
const COR_SELECAO := Color("dccfae")

## Tempo para abrir e fechar, em segundos.
@export var duracao_fade := 0.2
## Quanto tempo a tinta leva para se espalhar num trecho que acabou de voltar.
@export var duracao_tinta := 1.8

var _estava_pausado := false
var _pronto := false
var _sub_tela := false
var _altura_pagina := 0.0
var _fontes: Array[Dictionary] = []  # fontes que dá para reler, em ordem
var _selecionada := 0
var _novos: Array = []  # trechos que ganham tinta quando o livro termina de abrir
var _estilo_marcado := StyleBoxFlat.new()
var _estilo_normal := StyleBoxEmpty.new()

@onready var fundo: ColorRect = $Fundo
@onready var livro: TextureRect = $Livro
@onready var pagina_esquerda: VBoxContainer = $Livro/PaginaEsquerda
@onready var trechos_esquerda: VBoxContainer = %TrechosEsquerda
@onready var trechos_direita: VBoxContainer = %TrechosDireita
@onready var lista_fontes: VBoxContainer = %ListaFontes
@onready var dica: Label = %Dica


func _ready() -> void:
	_estava_pausado = get_tree().paused
	get_tree().paused = true
	fundo.modulate.a = 0.0
	livro.modulate.a = 0.0
	_altura_pagina = pagina_esquerda.size.y
	_estilo_marcado.bg_color = COR_SELECAO
	_estilo_marcado.border_width_left = 2
	_estilo_marcado.border_color = COR_NOME
	for estilo: StyleBox in [_estilo_marcado, _estilo_normal]:
		estilo.content_margin_left = 4
		estilo.content_margin_right = 2

	var capitulo: CapituloLivro = Livro.capitulo
	%Subtitulo.text = capitulo.subtitulo
	%Titulo.text = capitulo.titulo
	for trecho in capitulo.trechos:
		_adicionar_trecho(trecho)
	_montar_fontes(capitulo)

	# O Godot leva dois quadros para medir os textos que quebram linha
	await get_tree().process_frame
	await get_tree().process_frame
	_passar_para_a_direita()
	_abrir()


func _unhandled_input(event: InputEvent) -> void:
	if not _pronto or _sub_tela:
		return
	if event.is_action_pressed("livro") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_fechar()
	elif event.is_action_pressed("up"):
		get_viewport().set_input_as_handled()
		_mover(-1)
	elif event.is_action_pressed("down"):
		get_viewport().set_input_as_handled()
		_mover(1)
	elif event.is_action_pressed("interagir"):
		get_viewport().set_input_as_handled()
		_reler()


# --- Montagem -------------------------------------------------------------

func _adicionar_trecho(trecho: TrechoLivro) -> void:
	var estado := TRECHO.Estado.APAGADO
	if trecho.borrado:
		estado = TRECHO.Estado.BORRADO
	elif Livro.foi_descoberto(trecho.id):
		estado = TRECHO.Estado.REVELADO
	var view := TRECHO.new()
	trechos_esquerda.add_child(view)
	if estado == TRECHO.Estado.REVELADO and not Livro.vistos.has(trecho.id):
		# Acabou de ser descoberto: começa apagado e a tinta aparece na frente do jogador
		view.montar(trecho, TRECHO.Estado.APAGADO)
		_novos.append(view)
		Livro.vistos[trecho.id] = true
	else:
		view.montar(trecho, estado)


## O que não coube na página da esquerda vai para a da direita.
func _passar_para_a_direita() -> void:
	var mover := false
	for view: Control in trechos_esquerda.get_children():
		var fim := trechos_esquerda.position.y + view.position.y + view.size.y
		if mover or fim > _altura_pagina:
			mover = true
			view.reparent(trechos_direita, false)


func _montar_fontes(capitulo: CapituloLivro) -> void:
	for trecho in capitulo.trechos:
		if trecho.borrado or trecho.fonte_nome == "":
			continue
		if Livro.foi_descoberto(trecho.id):
			_fontes.append(_criar_fonte(trecho))
		else:
			_criar_fonte_apagada()
	if _fontes.is_empty():
		dica.text = "[Tab] fechar"
	_atualizar_selecao()


func _criar_fonte(trecho: TrechoLivro) -> Dictionary:
	var caixa := PanelContainer.new()
	var textos := VBoxContainer.new()
	textos.add_theme_constant_override("separation", -2)
	caixa.add_child(textos)
	textos.add_child(_label(trecho.fonte_nome, 8, COR_NOME))
	if trecho.fonte_detalhe != "":
		textos.add_child(_label(trecho.fonte_detalhe, 7, COR_DETALHE))
	lista_fontes.add_child(caixa)
	return {"id": trecho.id, "trecho": trecho, "caixa": caixa}


func _criar_fonte_apagada() -> void:
	var item := Control.new()
	item.custom_minimum_size = Vector2(0, 17)
	item.draw.connect(_desenhar_fonte_apagada.bind(item))
	lista_fontes.add_child(item)


func _desenhar_fonte_apagada(item: Control) -> void:
	item.draw_rect(Rect2(4, 4, 58, 3), COR_FANTASMA)
	item.draw_rect(Rect2(4, 11, 38, 3), COR_FANTASMA)


func _label(texto: String, tamanho: int, cor: Color) -> Label:
	var label := Label.new()
	label.text = texto
	label.add_theme_font_override("font", FONTE_UI)
	label.add_theme_font_size_override("font_size", tamanho)
	label.add_theme_color_override("font_color", cor)
	return label


# --- Abrir, fechar, escolher ---------------------------------------------

func _abrir() -> void:
	var y_final := livro.position.y
	livro.position.y += 6.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(fundo, "modulate:a", 1.0, duracao_fade)
	tween.tween_property(livro, "modulate:a", 1.0, duracao_fade)
	tween.tween_property(livro, "position:y", y_final, duracao_fade) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tween.finished
	_pronto = true
	for view in _novos:
		await view.revelar(duracao_tinta)


func _fechar() -> void:
	_pronto = false
	var tween := create_tween().set_parallel(true)
	tween.tween_property(fundo, "modulate:a", 0.0, duracao_fade)
	tween.tween_property(livro, "modulate:a", 0.0, duracao_fade)
	await tween.finished
	get_tree().paused = _estava_pausado
	fechado.emit()
	queue_free()


func _mover(passo: int) -> void:
	if _fontes.size() < 2:
		return
	_selecionada = wrapi(_selecionada + passo, 0, _fontes.size())
	_atualizar_selecao()


func _atualizar_selecao() -> void:
	for i in _fontes.size():
		var marcada := i == _selecionada
		var item: Dictionary = _fontes[i]
		item["caixa"].add_theme_stylebox_override("panel",
				_estilo_marcado if marcada else _estilo_normal)


## Abre a fonte escolhida por cima do livro (a carta ou a conversa inteira).
func _reler() -> void:
	if _fontes.is_empty():
		return
	var item: Dictionary = _fontes[_selecionada]
	var trecho: TrechoLivro = item["trecho"]
	var fonte: Dictionary = Livro.descobertos.get(item["id"], {})
	var tela: Node
	match fonte.get("tipo", ""):
		"carta":
			tela = TELA_CARTA.instantiate()
			tela.titulo = fonte.get("titulo", "")
			tela.texto = fonte.get("texto", "")
			tela.data = fonte.get("data", "")
			tela.pensamento = fonte.get("pensamento", "")
		"conversa":
			tela = TELA_TRANSCRICAO.instantiate()
			tela.titulo = trecho.fonte_nome
			tela.detalhe = trecho.fonte_detalhe
			tela.falas = fonte.get("falas", [])
		_:
			return
	_sub_tela = true
	tela.fechada.connect(_voltou_da_fonte)
	get_tree().current_scene.add_child(tela)


func _voltou_da_fonte() -> void:
	_sub_tela = false
