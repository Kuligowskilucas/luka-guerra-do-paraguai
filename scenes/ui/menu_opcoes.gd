class_name MenuOpcoes
extends VBoxContainer
## Lista de opções no estilo do jogo: os botões filhos viram as opções. A escolhida
## ganha o "›" e fica clara; as outras ficam apagadas. W/S ou setas escolhem (dando a
## volta), E, Enter ou Espaço confirmam, e o mouse também funciona. O Tab não mexe aqui
## (no jogo ele é o livro). Quem usa liga o "pressed" de cada botão.
## Usado na tela inicial e no menu de pausa.

## Transparência das opções que não estão escolhidas.
@export var apagado := 0.55
## Som ao trocar de opção (vazio = sem som).
@export var som_mover: AudioStream = preload("res://assets/sons/menu_mover.wav")
## Som ao confirmar. Um botão com o metadado "sem_som_confirmar" não toca (a tela toca o dela).
@export var som_confirmar: AudioStream = preload("res://assets/sons/menu_confirmar.wav")
@export_range(-40, 6) var volume_db := -8.0

var _tocador_mover: AudioStreamPlayer
var _tocador_confirmar: AudioStreamPlayer
var _calado := false  # escolher pelo código (liberar) não faz som


func _ready() -> void:
	_tocador_mover = _tocador(som_mover)
	_tocador_confirmar = _tocador(som_confirmar)
	var lista := botoes()
	for i in lista.size():
		var botao := lista[i]
		botao.set_meta("rotulo", botao.text)
		botao.focus_next = botao.get_path()
		botao.focus_previous = botao.get_path()
		botao.focus_neighbor_top = lista[(i - 1 + lista.size()) % lista.size()].get_path()
		botao.focus_neighbor_bottom = lista[(i + 1) % lista.size()].get_path()
		botao.mouse_entered.connect(func() -> void:
			if not botao.disabled:
				botao.grab_focus())
		botao.focus_entered.connect(_marcar.bind(botao))
		botao.focus_entered.connect(_tocar_mover)
		botao.focus_exited.connect(_marcar.bind(botao))
		botao.pressed.connect(func() -> void:
			if not botao.has_meta("sem_som_confirmar"):
				_tocador_confirmar.play())
		_marcar(botao)


func botoes() -> Array[Button]:
	var lista: Array[Button] = []
	for filho in get_children():
		if filho is Button and filho.visible:
			lista.append(filho)
	return lista


## Liga ou desliga as opções (desligadas durante as animações). Ligando, escolhe uma.
func liberar(ligar: bool, escolher := 0) -> void:
	var lista := botoes()
	for botao in lista:
		botao.disabled = not ligar
	if ligar and not lista.is_empty():
		_calado = true
		lista[clampi(escolher, 0, lista.size() - 1)].grab_focus()
		_calado = false


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var lista := botoes()
	var focado := get_viewport().gui_get_focus_owner() as Button
	if focado == null or not focado in lista or focado.disabled:
		return
	# As setas o Godot já trata sozinho; aqui entram W/S e o E
	if event is InputEventKey and (event as InputEventKey).physical_keycode in [KEY_UP, KEY_DOWN]:
		return
	var i := lista.find(focado)
	if event.is_action_pressed("up"):
		lista[(i - 1 + lista.size()) % lista.size()].grab_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("down"):
		lista[(i + 1) % lista.size()].grab_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interagir"):
		get_viewport().set_input_as_handled()
		focado.pressed.emit()


func _tocador(som: AudioStream) -> AudioStreamPlayer:
	var tocador := AudioStreamPlayer.new()
	tocador.stream = som
	tocador.volume_db = volume_db
	add_child(tocador)
	return tocador


func _tocar_mover() -> void:
	if not _calado:
		_tocador_mover.play()


func _marcar(botao: Button) -> void:
	var escolhido := botao.has_focus()
	botao.text = ("›  " if escolhido else "   ") + str(botao.get_meta("rotulo", botao.text))
	botao.modulate = Color(1, 1, 1, 1) if escolhido else Color(1, 1, 1, apagado)
