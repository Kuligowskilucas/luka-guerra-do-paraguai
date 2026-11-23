@tool
extends Marker2D
## Um ponto da patrulha do vigia. Fica dentro do nó da patrulha;
## a ordem da patrulha é a ordem dos pontos na lista da cena.

## Segundos parado aqui olhando em volta (0 = passa direto, sem parar).
## Na pausa ele olha para os 4 lados, um de cada vez, começando para onde chegou olhando.
@export_range(0.0, 10.0, 0.1, "or_greater", "suffix:s") var pausa := 0.0:
	set(valor):
		pausa = maxf(valor, 0.0)
		_avisar_patrulha()


func _ready() -> void:
	set_notify_local_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED:
		_avisar_patrulha()


# No editor, a patrulha redesenha o caminho quando o ponto muda ou é arrastado.
func _avisar_patrulha() -> void:
	var pai := get_parent() as CanvasItem
	if pai:
		pai.queue_redraw()
