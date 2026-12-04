extends Control
## Tela inicial: o Marquês de Olinda navegando de noite, título e menu (Jogar, Sair).
## Jogar escurece a tela e vai para a abertura (o quarto do Luka).
## Teclado: W/S ou setas escolhem; E, Enter ou Espaço confirmam. O mouse também funciona.

const PASSAGEM := preload("res://scenes/abertura/passagem.gd")

## Cena que o Jogar abre.
@export_file("*.tscn") var cena_jogar := "res://scenes/abertura/abertura.tscn"
## Tempo da tela clareando no começo, em segundos.
@export var duracao_entrada := 1.6
## Tempo da tela escurecendo ao escolher, em segundos.
@export var duracao_saida := 0.9
## Estrelas que piscam (posições em pixels do jogo).
@export var estrelas_piscando: Array[Vector2] = [
	Vector2(48, 12), Vector2(176, 18), Vector2(226, 52), Vector2(118, 84), Vector2(20, 78), Vector2(300, 70)]

@onready var preto: ColorRect = $Preto
@onready var titulo: Control = $Titulo
@onready var menu: VBoxContainer = $Menu
@onready var botao_jogar: Button = %Jogar
@onready var botao_sair: Button = %Sair
@onready var navio: TextureRect = $Navio

var _saindo := false


func _ready() -> void:
	get_tree().paused = false
	for botao: Button in [botao_jogar, botao_sair]:
		botao.set_meta("rotulo", botao.text)
		# Tab é o livro no jogo: aqui ele não troca a opção escolhida
		botao.focus_next = botao.get_path()
		botao.focus_previous = botao.get_path()
		botao.mouse_entered.connect(botao.grab_focus)
		botao.focus_entered.connect(_marcar.bind(botao))
		botao.focus_exited.connect(_marcar.bind(botao))
		_marcar(botao)
	botao_jogar.pressed.connect(_jogar)
	botao_sair.pressed.connect(_sair)
	_balancar_navio()
	_piscar_estrelas()

	# Entrada: clareia, depois aparecem o título e o menu
	menu.modulate.a = 0.0
	titulo.modulate.a = 0.0
	preto.color.a = 1.0
	_liberar_menu(false)
	var tween := create_tween()
	tween.tween_property(preto, "color:a", 0.0, duracao_entrada)
	tween.tween_property(titulo, "modulate:a", 1.0, 0.8)
	tween.tween_property(menu, "modulate:a", 1.0, 0.5)
	tween.tween_callback(_liberar_menu.bind(true))


func _unhandled_input(event: InputEvent) -> void:
	if _saindo or botao_jogar.disabled:
		return
	var focado := get_viewport().gui_get_focus_owner() as Button
	if event.is_action_pressed("up") or event.is_action_pressed("down"):
		# W/S também andam no menu (as setas o Godot já trata sozinho)
		if event is InputEventKey and (event as InputEventKey).physical_keycode in [KEY_UP, KEY_DOWN]:
			return
		var outro := botao_sair if focado == botao_jogar else botao_jogar
		outro.grab_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interagir") and focado:
		focado.pressed.emit()
		get_viewport().set_input_as_handled()


func _liberar_menu(liberar: bool) -> void:
	botao_jogar.disabled = not liberar
	botao_sair.disabled = not liberar
	if liberar:
		botao_jogar.grab_focus()


## O escolhido ganha o marcador e fica claro; o outro fica apagado.
func _marcar(botao: Button) -> void:
	var escolhido := botao.has_focus()
	botao.text = ("›  " if escolhido else "   ") + str(botao.get_meta("rotulo"))
	botao.modulate = Color(1, 1, 1, 1) if escolhido else Color(1, 1, 1, 0.55)


func _jogar() -> void:
	if _saindo:
		return
	_saindo = true
	_liberar_menu(false)
	var tween := create_tween()
	tween.tween_property(preto, "color:a", 1.0, duracao_saida)
	await tween.finished
	PASSAGEM.new().atravessar(get_tree(), cena_jogar)


func _sair() -> void:
	if _saindo:
		return
	_saindo = true
	_liberar_menu(false)
	var tween := create_tween()
	tween.tween_property(preto, "color:a", 1.0, duracao_saida * 0.7)
	await tween.finished
	get_tree().quit()


## O navio sobe e desce 1 pixel, devagar.
func _balancar_navio() -> void:
	var y := navio.position.y
	var tween := create_tween().set_loops()
	tween.tween_interval(1.3)
	tween.tween_callback(func() -> void: navio.position.y = y - 1)
	tween.tween_interval(1.3)
	tween.tween_callback(func() -> void: navio.position.y = y)


func _piscar_estrelas() -> void:
	for pos in estrelas_piscando:
		# uma cruzinha: o meio claro e as quatro pontas mais fracas
		var ponto := Control.new()
		ponto.position = pos
		ponto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for d in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var px := ColorRect.new()
			px.color = Color("#e8eeff") if d == Vector2.ZERO else Color("#7d89b4")
			px.size = Vector2.ONE
			px.position = d
			px.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ponto.add_child(px)
		$Estrelas.add_child(ponto)
		var tween := create_tween().set_loops()
		tween.tween_interval(randf_range(0.5, 4.0))
		tween.tween_property(ponto, "modulate:a", 0.15, 0.3)
		tween.tween_interval(randf_range(0.1, 0.5))
		tween.tween_property(ponto, "modulate:a", 1.0, 0.3)
