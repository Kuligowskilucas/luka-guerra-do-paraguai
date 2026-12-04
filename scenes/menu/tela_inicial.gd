extends Control
## Tela inicial: o Marquês de Olinda navegando de noite, título e menu (Jogar, Sair).
## Jogar escurece a tela e vai para a abertura (o quarto do Luka).
## As opções usam o MenuOpcoes (scenes/ui/menu_opcoes.gd): W/S ou setas, E/Enter, mouse.

const PASSAGEM := preload("res://scenes/abertura/passagem.gd")

## Cena que o Jogar abre.
@export_file("*.tscn") var cena_jogar := "res://scenes/abertura/abertura.tscn"
## Tempo da tela clareando no começo, em segundos.
@export var duracao_entrada := 1.6
## Tempo da tela escurecendo ao escolher, em segundos (cabe o apito do navio).
@export var duracao_saida := 1.2
@export_group("Som")
## Volume do som ambiente em loop (vento e grilos, `rio_noite.wav`).
@export_range(-40, 6) var volume_ambiente_db := -6.0
@export_range(-40, 6) var volume_apito_db := -8.0
## Estrelas que piscam (posições em pixels do jogo).
@export var estrelas_piscando: Array[Vector2] = [
	Vector2(48, 12), Vector2(176, 18), Vector2(226, 52), Vector2(118, 84), Vector2(20, 78), Vector2(300, 70)]

@onready var preto: ColorRect = $Preto
@onready var titulo: Control = $Titulo
@onready var menu: MenuOpcoes = $Menu
@onready var navio: TextureRect = $Navio
@onready var ambiente: AudioStreamPlayer = $Ambiente
@onready var apito: AudioStreamPlayer = $Apito

var _saindo := false


func _ready() -> void:
	get_tree().paused = false
	%Jogar.pressed.connect(_jogar)
	%Sair.pressed.connect(_sair)
	_balancar_navio()
	_piscar_estrelas()
	_comecar_ambiente()

	# Entrada: clareia, depois aparecem o título e o menu
	menu.modulate.a = 0.0
	titulo.modulate.a = 0.0
	preto.color.a = 1.0
	menu.liberar(false)
	var tween := create_tween()
	tween.tween_property(preto, "color:a", 0.0, duracao_entrada)
	tween.tween_property(titulo, "modulate:a", 1.0, 0.8)
	tween.tween_property(menu, "modulate:a", 1.0, 0.5)
	tween.tween_callback(menu.liberar.bind(true))


func _jogar() -> void:
	if _saindo:
		return
	_saindo = true
	menu.liberar(false)
	apito.volume_db = volume_apito_db
	apito.play()  # o navio apita
	var tween := create_tween().set_parallel()
	tween.tween_property(preto, "color:a", 1.0, duracao_saida)
	tween.tween_property(ambiente, "volume_db", -40.0, duracao_saida)
	await tween.finished
	PASSAGEM.new().atravessar(get_tree(), cena_jogar)


func _sair() -> void:
	if _saindo:
		return
	_saindo = true
	menu.liberar(false)
	var tween := create_tween().set_parallel()
	tween.tween_property(preto, "color:a", 1.0, duracao_saida * 0.6)
	tween.tween_property(ambiente, "volume_db", -40.0, duracao_saida * 0.6)
	await tween.finished
	get_tree().quit()


## O ambiente (vento e grilos) em loop, entrando junto com a imagem.
func _comecar_ambiente() -> void:
	var som := ambiente.stream as AudioStreamWAV
	if som:
		som.loop_mode = AudioStreamWAV.LOOP_FORWARD
		som.loop_begin = 0
		som.loop_end = roundi(som.get_length() * som.mix_rate)
	ambiente.volume_db = -40.0
	ambiente.play()
	create_tween().tween_property(ambiente, "volume_db", volume_ambiente_db, duracao_entrada + 0.6)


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
