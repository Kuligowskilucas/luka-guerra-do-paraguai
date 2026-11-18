extends CanvasLayer

## Tempo do escurecimento da tela, em segundos.
@export var duracao_fade := 0.8

## Quem instancia a tela pode trocar a mensagem antes de colocá-la na cena.
var mensagem := ""

@onready var fundo: ColorRect = $Fundo
@onready var centro: VBoxContainer = $Fundo/Centro
@onready var botao: Button = $Fundo/Centro/Recomecar


func _ready() -> void:
	add_to_group("tela_capturado")
	if mensagem != "":
		($Fundo/Centro/Mensagem as Label).text = mensagem
	# O livro não volta junto com a fase: avisa o que continua guardado nele
	var guardado := Livro.resumo_guardado()
	var linha_guardado := $Fundo/Centro/Guardado as Label
	linha_guardado.visible = guardado != ""
	linha_guardado.text = "O livro guardou: %s." % guardado
	get_tree().paused = true
	botao.disabled = true
	botao.pressed.connect(_recomecar)

	var tween := create_tween()
	tween.tween_property(fundo, "modulate:a", 1.0, duracao_fade)
	tween.tween_property(centro, "modulate:a", 1.0, 0.4)
	tween.tween_callback(_liberar_botao)


func _liberar_botao() -> void:
	botao.disabled = false
	botao.grab_focus()  


func _recomecar() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()
