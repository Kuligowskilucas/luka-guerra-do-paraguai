extends CanvasLayer
## Aviso no canto da tela quando o livro registra algo novo.
## Depois de alguns segundos o texto some e fica só o livrinho piscando,
## até o jogador abrir o livro.

## Segundos que o texto "O livro mudou..." fica na tela.
@export var tempo_texto := 5.0

@onready var painel: PanelContainer = $Painel
@onready var lembrete: TextureRect = $Lembrete

var _tween: Tween


func _ready() -> void:
	painel.visible = false
	lembrete.visible = false


func mostrar() -> void:
	_parar()
	lembrete.visible = false
	painel.visible = true
	painel.modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(painel, "modulate:a", 1.0, 0.25)
	_tween.tween_interval(tempo_texto)
	_tween.tween_property(painel, "modulate:a", 0.0, 0.4)
	_tween.tween_callback(_so_o_lembrete)


func esconder() -> void:
	_parar()
	painel.visible = false
	lembrete.visible = false


func _so_o_lembrete() -> void:
	painel.visible = false
	lembrete.visible = true
	lembrete.modulate.a = 1.0
	_tween = create_tween().set_loops()
	_tween.tween_property(lembrete, "modulate:a", 0.35, 0.7)
	_tween.tween_property(lembrete, "modulate:a", 1.0, 0.7)


func _parar() -> void:
	if _tween:
		_tween.kill()
		_tween = null
