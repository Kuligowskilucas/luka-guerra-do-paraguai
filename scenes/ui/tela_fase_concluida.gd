extends CanvasLayer
## Tela de fim de fase (versão simples). Mesmo esquema da tela de capturado:
## pausa o jogo, escurece e mostra o botão.

## Tempo do escurecimento da tela, em segundos.
@export var duracao_fade := 0.8

@onready var fundo: ColorRect = $Fundo
@onready var centro: VBoxContainer = $Fundo/Centro
@onready var botao: Button = $Fundo/Centro/JogarDeNovo


func _ready() -> void:
	add_to_group("tela_fase_concluida")
	get_tree().paused = true
	botao.disabled = true
	botao.pressed.connect(_jogar_de_novo)

	var tween := create_tween()
	tween.tween_property(fundo, "modulate:a", 1.0, duracao_fade)
	tween.tween_property(centro, "modulate:a", 1.0, 0.4)
	tween.tween_callback(_liberar_botao)


func _liberar_botao() -> void:
	botao.disabled = false
	botao.grab_focus()


func _jogar_de_novo() -> void:
	# Num teste com a ficha (scenes/teste/), volta para a ficha do próximo testador
	var registro := get_tree().root.get_node_or_null("RegistroTeste")
	if registro and registro.em_teste:
		registro.ir_para_ficha()
		return
	Livro.zerar()  # jogar de novo é começar do zero, com o livro apagado
	get_tree().paused = false
	get_tree().reload_current_scene()
