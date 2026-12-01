extends CanvasLayer
## O Luka abre o livro estranho na escrivaninha e lê o capítulo da guerra.
## Quando o jogador aperta E, o parágrafo da captura (12/11/1864) borra primeiro,
## depois a tinta some do resto da página e o livro puxa o Luka para dentro.
## Os textos vêm do mesmo capítulo do livro do jogo (capitulo_1_estopim.tres):
## é o mesmo livro que ele vai preencher no porão.

signal sumindo  ## a tinta começou a sumir (o Luka estranha)
signal puxando  ## o livro está puxando o Luka
signal acabou   ## tela toda preta: hora de trocar para o porão

const TINTA := preload("res://scenes/livro/tinta.gdshader")
const FONTE_TEXTO := preload("res://assets/fontes/pt_serif_regular.ttf")
const FONTE_CABECALHO := preload("res://assets/fontes/pt_serif_bold.ttf")
const SOM_PUXAR := preload("res://assets/sons/livro_suga.wav")
const COR_TEXTO := Color("2e2823")
const COR_CABECALHO := Color("6b5d48")
const LARGURA_PAGINA := 132.0

## Tempo para o livro aparecer, em segundos.
@export var duracao_fade := 0.3
## Tempo mínimo com o livro aberto antes de o E funcionar (para dar tempo de ler).
@export var tempo_minimo_lendo := 1.5
## Tempo para o parágrafo da captura borrar (é o primeiro a sumir).
@export var duracao_borrao := 1.4
## Tempo para a tinta sumir do resto da página.
@export var duracao_sumir := 2.0
## Tempo do livro puxando o Luka (aumenta, gira e escurece).
@export var duracao_puxar := 1.2

@onready var fundo: ColorRect = $Fundo
@onready var livro: TextureRect = $Livro
@onready var ilustracao: TextureRect = %Ilustracao
@onready var dica: Label = %Dica

var _textos: Array[Label] = []   # tudo o que a tinta apaga
var _captura: Array[Label] = []  # o parágrafo de 12/11, que some primeiro
var _pronto := false
var _foi := false


func _ready() -> void:
	fundo.modulate.a = 0.0
	livro.modulate.a = 0.0
	dica.visible = false

	var capitulo: CapituloLivro = Livro.capitulo
	%Subtitulo.text = capitulo.subtitulo
	%Titulo.text = capitulo.titulo
	_textos.append_array([%Subtitulo, %Titulo, %Legenda])
	var total := capitulo.trechos.size()
	for i in total:
		var trecho: TrechoLivro = capitulo.trechos[i]
		var ultimo := i == total - 1
		var destino: VBoxContainer = %TrechosDireita if ultimo else %TrechosEsquerda
		var labels := _adicionar_trecho(destino, trecho)
		if ultimo:
			_captura = labels  # na página da direita, embaixo do vapor
		else:
			_textos.append_array(labels)

	# O Godot leva dois quadros para medir os textos que quebram linha
	await get_tree().process_frame
	await get_tree().process_frame
	for label in _textos + _captura:
		_por_tinta(label)
	livro.pivot_offset = livro.size / 2.0

	var abrir := create_tween().set_parallel()
	abrir.tween_property(fundo, "modulate:a", 1.0, duracao_fade)
	abrir.tween_property(livro, "modulate:a", 1.0, duracao_fade)
	await abrir.finished
	await create_tween().tween_interval(tempo_minimo_lendo).finished
	_pronto = true
	dica.visible = true


func _input(event: InputEvent) -> void:
	if not _pronto or _foi:
		return
	if event.is_action_pressed("interagir") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_comecar()


## Começa a tinta sumindo e o livro puxando. Também dá para chamar de fora (testes).
func _comecar() -> void:
	if _foi:
		return
	_foi = true
	dica.visible = false
	sumindo.emit()

	# 1. A captura borra primeiro, com o livro tremendo de leve
	var borrao := create_tween().set_parallel()
	for label in _captura:
		borrao.tween_method(_progresso.bind(label), 1.0, 0.0, duracao_borrao)
	var x := livro.position.x
	var tremer := create_tween()
	for i in 8:
		tremer.tween_property(livro, "position:x", x + (1.0 if i % 2 == 0 else -1.0), duracao_borrao / 8.0)
	tremer.tween_property(livro, "position:x", x, 0.05)
	await borrao.finished

	# 2. O resto da tinta some
	var sumir := create_tween().set_parallel()
	for label in _textos:
		sumir.tween_method(_progresso.bind(label), 1.0, 0.0, duracao_sumir)
	sumir.tween_property(ilustracao, "modulate:a", 0.0, duracao_sumir * 0.8)
	await sumir.finished

	# 3. O livro puxa o Luka
	puxando.emit()
	var som := AudioStreamPlayer.new()
	som.stream = SOM_PUXAR
	add_child(som)
	som.play()
	var puxar := create_tween().set_parallel() \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	puxar.tween_property(livro, "scale", Vector2(3.2, 3.2), duracao_puxar)
	puxar.tween_property(livro, "rotation", 0.5, duracao_puxar)
	puxar.tween_property(livro, "modulate", Color.BLACK, duracao_puxar)
	await puxar.finished
	acabou.emit()


func _adicionar_trecho(destino: VBoxContainer, trecho: TrechoLivro) -> Array[Label]:
	var bloco := VBoxContainer.new()
	bloco.add_theme_constant_override("separation", 0)
	destino.add_child(bloco)
	var labels: Array[Label] = []
	if trecho.cabecalho != "":
		labels.append(_novo_label(bloco, trecho.cabecalho, FONTE_CABECALHO, COR_CABECALHO))
	labels.append(_novo_label(bloco, trecho.texto, FONTE_TEXTO, COR_TEXTO))
	return labels


func _novo_label(pai: Control, texto: String, fonte: Font, cor: Color) -> Label:
	var label := Label.new()
	label.text = texto
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = LARGURA_PAGINA
	label.add_theme_font_override("font", fonte)
	label.add_theme_font_size_override("font_size", 8)
	label.add_theme_color_override("font_color", cor)
	label.add_theme_constant_override("line_spacing", -3)  # cabe na página
	pai.add_child(label)
	return label


func _por_tinta(label: Label) -> void:
	var material := ShaderMaterial.new()
	material.shader = TINTA
	material.set_shader_parameter("tamanho", label.size)
	material.set_shader_parameter("progresso", 1.0)
	label.material = material


func _progresso(valor: float, label: Label) -> void:
	(label.material as ShaderMaterial).set_shader_parameter("progresso", valor)
