extends CanvasLayer
## Menu de pausa (autoload "Pausa", em Projeto → Configurações → Autoload).
## Esc durante o jogo abre: Continuar, Recomeçar e Sair para o menu. Esc de novo continua.
## Só abre com o Luka na cena e nenhuma outra tela aberta (livro, carta, capturado...):
## essas telas pausam o jogo e cuidam do próprio Esc antes de chegar aqui.
## Recomeçar = o mesmo que ser pego: a cena recomeça e o livro continua com o que guardou.
## Sair para o menu = volta para a tela inicial, com o livro apagado.

const PASSAGEM := preload("res://scenes/abertura/passagem.gd")
const TELA_INICIAL := "res://scenes/menu/tela_inicial.tscn"

## Tempo para o menu aparecer e sumir, em segundos.
@export var duracao_fade := 0.15
## Tempo para escurecer de vez ao recomeçar ou sair, em segundos.
@export var duracao_saida := 0.35

@onready var fundo: ColorRect = $Fundo
@onready var centro: VBoxContainer = $Centro
@onready var opcoes: MenuOpcoes = %Opcoes

var aberta := false
var _ocupada := false  # animando: o Esc e as opções esperam


func _ready() -> void:
	visible = false
	%Continuar.pressed.connect(fechar)
	%Recomecar.pressed.connect(_recomecar)
	%Sair.pressed.connect(_sair)


func pode_pausar() -> bool:
	var arvore := get_tree()
	return not aberta and not arvore.paused and arvore.current_scene != null \
			and arvore.get_first_node_in_group("jogador") != null \
			and arvore.get_first_node_in_group("passagem") == null


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if aberta:
		get_viewport().set_input_as_handled()
		if not _ocupada:
			fechar()
	elif pode_pausar():
		get_viewport().set_input_as_handled()
		abrir()


func abrir() -> void:
	aberta = true
	_ocupada = true
	get_tree().paused = true
	visible = true
	fundo.color.a = 0.65
	fundo.modulate.a = 0.0
	centro.modulate.a = 0.0
	opcoes.liberar(false)
	var tween := create_tween().set_parallel()
	tween.tween_property(fundo, "modulate:a", 1.0, duracao_fade)
	tween.tween_property(centro, "modulate:a", 1.0, duracao_fade)
	tween.chain().tween_callback(func() -> void:
		_ocupada = false
		opcoes.liberar(true))


func fechar() -> void:
	if not aberta or _ocupada:
		return
	_ocupada = true
	opcoes.liberar(false)
	var tween := create_tween().set_parallel()
	tween.tween_property(fundo, "modulate:a", 0.0, duracao_fade)
	tween.tween_property(centro, "modulate:a", 0.0, duracao_fade)
	tween.chain().tween_callback(func() -> void:
		visible = false
		aberta = false
		_ocupada = false
		get_tree().paused = false)


func _recomecar() -> void:
	var cena := get_tree().current_scene.scene_file_path
	await _escurecer()
	PASSAGEM.new().atravessar(get_tree(), cena)


func _sair() -> void:
	# Num teste com a ficha (scenes/teste/), sair conta como o professor encerrar (F10)
	var registro := get_tree().root.get_node_or_null("RegistroTeste")
	await _escurecer()
	if registro and registro.em_teste:
		registro._terminar("não terminou: saiu pelo menu de pausa no ato %d" % registro._ato())
		registro.ir_para_ficha()
		return
	Livro.zerar()
	get_tree().change_scene_to_file(TELA_INICIAL)


## Escurece de vez, fecha o menu e despausa (para a próxima cena começar normal).
func _escurecer() -> void:
	_ocupada = true
	opcoes.liberar(false)
	var tween := create_tween().set_parallel()
	tween.tween_property(fundo, "color:a", 1.0, duracao_saida)
	tween.tween_property(centro, "modulate:a", 0.0, duracao_saida * 0.6)
	await tween.finished
	visible = false
	aberta = false
	_ocupada = false
	get_tree().paused = false
