@tool
extends Node2D
## Caminho da patrulha do vigia. Os pontos são os filhos (ponto_patrulha.gd), na ordem
## da lista: ele vai do primeiro ao último e volta para o primeiro.
## Mais pontos = duplique um ponto (Ctrl+D) e arraste. A pausa fica em cada ponto.
##
## Só no editor: desenha o caminho em linha reta entre os pontos (no jogo ele desvia
## das caixas pela navegação), o número e a pausa de cada ponto e, nos pontos com
## pausa, o círculo do que ele enxerga olhando em volta. No jogo nada disso aparece.
## (O Z Index 10 deste nó é só para o desenho ficar por cima das caixas no editor.)

## Raio do círculo nos pontos com pausa. Use o mesmo Alcance da visão do vigia.
@export var alcance_visao := 96.0:
	set(valor):
		alcance_visao = valor
		queue_redraw()

const COR_CAMINHO := Color(0.45, 0.65, 1.0, 0.9)
const COR_VISAO := Color(1.0, 0.45, 0.35, 0.45)


func _notification(what: int) -> void:
	if what == NOTIFICATION_CHILD_ORDER_CHANGED:
		queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var pontos: Array[Node2D] = []
	for filho in get_children():
		if filho is Node2D:
			pontos.append(filho)
	var fonte := ThemeDB.fallback_font
	for i in pontos.size():
		var aqui := pontos[i].position
		if pontos.size() > 1:
			var proximo := pontos[(i + 1) % pontos.size()].position
			draw_dashed_line(aqui, proximo, COR_CAMINHO, 1.0, 4.0)
		var pausa := 0.0
		if "pausa" in pontos[i]:
			pausa = float(pontos[i].get("pausa"))
		var rotulo := str(i + 1)
		if pausa > 0.0:
			rotulo += " (%ss)" % str(snappedf(pausa, 0.1))
			draw_arc(aqui, alcance_visao, 0.0, TAU, 48, COR_VISAO, 1.0)
		draw_string(fonte, aqui + Vector2(4, -4), rotulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, COR_CAMINHO)
