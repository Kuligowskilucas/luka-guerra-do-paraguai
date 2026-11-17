extends Area2D
## Saída da fase. Quando o Luka sobe até o alto da escada, a fase termina.
## Fica em cima do tile da escada; o tamanho da área define o quanto ele precisa subir.

signal subiu

## Tela mostrada ao sair. Depois pode virar a próxima fase ou o fim da demo.
@export var tela_final: PackedScene = preload("res://scenes/ui/tela_fase_concluida.tscn")

var _concluida := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(corpo: Node2D) -> void:
	if _concluida or not corpo.is_in_group("jogador"):
		return
	# Se o guarda pegou o Luka no mesmo instante, vale a captura
	if get_tree().get_first_node_in_group("tela_capturado"):
		return
	_concluida = true
	subiu.emit()
	get_tree().current_scene.add_child(tela_final.instantiate())
