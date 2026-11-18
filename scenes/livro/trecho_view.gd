extends VBoxContainer
## Um parágrafo na página do livro, em um de três estados:
## - apagado: linhas desbotadas no lugar das palavras (falta descobrir);
## - revelado: o texto do livro, com o bilhete do Luka embaixo;
## - borrado: o cabeçalho e manchas de tinta (ainda não aconteceu).
## Os textos ocupam o mesmo espaço nos três estados, então nada pula quando
## a tinta aparece. Quem cria é a tela do livro (tela_livro.gd).

enum Estado { APAGADO, REVELADO, BORRADO }

const FONTE_TEXTO := preload("res://assets/fontes/pt_serif_regular.ttf")
const FONTE_CABECALHO := preload("res://assets/fontes/pt_serif_bold.ttf")
const FONTE_NOTA := preload("res://assets/fontes/nunito_semibold.ttf")
const SHADER_TINTA := preload("res://scenes/livro/tinta.gdshader")

const TAMANHO := 8
const ENTRELINHA := -2
const COR_TEXTO := Color("2e2823")
const COR_CABECALHO := Color("1d1814")
const COR_NOTA := Color("2c50a8")
const COR_FANTASMA := Color("d8cdb2")
const COR_MANCHA := Color("37302b")

var trecho: TrechoLivro
var estado := Estado.APAGADO

## 1 = linhas desbotadas inteiras; 0 = sumiram. A animação da tinta mexe nisso.
var fantasma := 1.0:
	set(valor):
		fantasma = valor
		queue_redraw()

var cabecalho: Label
var texto: Label
var nota: Label
var _linhas: Array = []  # por linha do texto: lista de Vector2(x, largura) de cada palavra


func montar(novo_trecho: TrechoLivro, novo_estado: Estado) -> void:
	trecho = novo_trecho
	estado = novo_estado
	add_theme_constant_override("separation", 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	cabecalho = _criar_label(trecho.cabecalho, FONTE_CABECALHO, COR_CABECALHO)
	texto = _criar_label(trecho.texto, FONTE_TEXTO, COR_TEXTO)
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nota = _criar_label(trecho.nota_luka, FONTE_NOTA, COR_NOTA)
	nota.visible = trecho.nota_luka.strip_edges() != "" and not trecho.borrado
	cabecalho.modulate.a = 0.0 if estado == Estado.APAGADO else 1.0
	texto.modulate.a = 1.0 if estado == Estado.REVELADO else 0.0
	nota.modulate.a = 1.0 if estado == Estado.REVELADO else 0.0
	fantasma = 0.0 if estado == Estado.REVELADO else 1.0
	texto.resized.connect(_medir_linhas)


## Faz o texto aparecer como tinta se espalhando. Espera terminar.
func revelar(duracao := 1.8) -> void:
	estado = Estado.REVELADO
	var materiais: Array[ShaderMaterial] = []
	for label: Label in [cabecalho, texto, nota]:
		var material := ShaderMaterial.new()
		material.shader = SHADER_TINTA
		material.set_shader_parameter("progresso", 0.0)
		material.set_shader_parameter("tamanho", label.size)
		label.material = material
		label.modulate.a = 1.0
		materiais.append(material)

	var tween := create_tween().set_parallel(true)
	tween.tween_property(materiais[0], "shader_parameter/progresso", 1.0, 0.4)
	tween.tween_property(self, "fantasma", 0.0, duracao * 0.8).set_delay(0.1)
	tween.tween_property(materiais[1], "shader_parameter/progresso", 1.0, duracao).set_delay(0.25)
	if nota.visible:
		tween.tween_property(materiais[2], "shader_parameter/progresso", 1.0, 0.6) \
				.set_delay(0.25 + duracao)
	await tween.finished
	for label: Label in [cabecalho, texto, nota]:
		label.material = null


func _criar_label(conteudo: String, fonte: Font, cor: Color) -> Label:
	var label := Label.new()
	label.text = conteudo
	label.add_theme_font_override("font", fonte)
	label.add_theme_font_size_override("font_size", TAMANHO)
	label.add_theme_color_override("font_color", cor)
	label.add_theme_constant_override("line_spacing", ENTRELINHA)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


# Mede onde cada palavra cai, para desenhar as linhas desbotadas e as manchas
# exatamente no lugar do texto.
func _medir_linhas() -> void:
	_linhas.clear()
	if texto.size.x <= 0.0:
		return
	var paragrafo := TextParagraph.new()
	paragrafo.add_string(trecho.texto, FONTE_TEXTO, TAMANHO)
	paragrafo.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND \
			| TextServer.BREAK_ADAPTIVE
	paragrafo.width = texto.size.x
	var espaco := _largura(" ", FONTE_TEXTO)
	for i in paragrafo.get_line_count():
		var faixa := paragrafo.get_line_range(i)
		var palavras: Array[Vector2] = []
		var x := 0.0
		for palavra in trecho.texto.substr(faixa.x, faixa.y - faixa.x).split(" ", false):
			var largura := _largura(palavra, FONTE_TEXTO)
			palavras.append(Vector2(x, largura))
			x += largura + espaco
		_linhas.append(palavras)
	queue_redraw()


func _largura(palavra: String, fonte: Font) -> float:
	return fonte.get_string_size(palavra, HORIZONTAL_ALIGNMENT_LEFT, -1, TAMANHO).x


func _altura_linha() -> float:
	return FONTE_TEXTO.get_height(TAMANHO) + ENTRELINHA


## Altura do meio das letras minúsculas, a partir do topo da linha.
func _meio_da_linha() -> float:
	return FONTE_TEXTO.get_ascent(TAMANHO) - 2.0


func _draw() -> void:
	if estado == Estado.BORRADO:
		_desenhar_manchas()
	elif fantasma > 0.0:
		_desenhar_desbotado()


func _desenhar_desbotado() -> void:
	var cor := COR_FANTASMA
	cor.a *= fantasma
	var meio := _meio_da_linha() - 1.5
	# cabeçalho
	var largura_cabecalho := _largura(trecho.cabecalho, FONTE_CABECALHO)
	draw_rect(Rect2(0, cabecalho.position.y + meio, largura_cabecalho, 3), cor)
	# uma faixa por palavra do texto
	for i in _linhas.size():
		var y := texto.position.y + i * _altura_linha() + meio
		for palavra: Vector2 in _linhas[i]:
			draw_rect(Rect2(palavra.x, y, palavra.y, 3), cor)


func _desenhar_manchas() -> void:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = hash(trecho.id + trecho.cabecalho)
	for i in _linhas.size():
		var y := texto.position.y + i * _altura_linha() + _meio_da_linha()
		for palavra: Vector2 in _linhas[i]:
			var x := palavra.x
			while x < palavra.x + palavra.y:
				var cor := COR_MANCHA
				cor.a = sorte.randf_range(0.78, 0.95)
				draw_circle(Vector2(x, y + sorte.randf_range(-1.2, 1.2)),
						sorte.randf_range(1.6, 3.2), cor)
				x += sorte.randf_range(1.5, 2.8)
		# respingos embaixo da linha
		if sorte.randf() < 0.6:
			var ponto := Vector2(sorte.randf_range(4.0, texto.size.x - 4.0),
					y + sorte.randf_range(3.5, 5.0))
			draw_circle(ponto, sorte.randf_range(0.8, 1.5), COR_MANCHA)
