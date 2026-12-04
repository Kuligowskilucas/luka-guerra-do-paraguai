@tool
extends Node2D
## Conversa que o Luka escuta escondido.
## Os personagens são os filhos deste nó (instâncias de npc.tscn), com o nome do nó
## igual ao nome usado no roteiro. A conversa anda sozinha, com o Luka ouvindo ou não
## (decisão de 02/12: antes ela só andava com ele ouvindo, e isso virava uma barreira
## invisível). Só para enquanto alguém desconfia. Uma fala conta como ouvida se o Luka
## passou dentro do círculo de escuta boa parte dela (parte_da_fala). Se alguém vê o
## Luka, é captura.
## No fim, eles vão embora pelo caminho_saida. Se o Luka ouviu falas bastantes
## (parte_para_o_livro), a conversa entra no livro e ele comenta o que ouviu.
## Com "comeca_ativa" desligado, eles começam fora da cena e só aparecem com chegar():
## descem pelo caminho_saida ao contrário até o lugar de cada um.

signal acabou  ## A conversa chegou ao fim, com o Luka ouvindo ou não (eles vão subir).
signal ouvida  ## A conversa acabou e o Luka ouviu o bastante: entrou no livro.
## Mais uma fala terminou (indice = a próxima), ouvida ou não. A fase guarda isso para
## a conversa continuar de onde parou se o Luka for pego.
signal avancou(indice: int)
## O Luka ouviu a fala "indice" (a fase guarda: o livro nunca esquece).
signal ouviu(indice: int)

const TELA_CAPTURADO := preload("res://scenes/ui/tela_capturado.tscn")
const LEGENDA := preload("res://scenes/ui/legenda.tscn")
const COR_LUKA := Color("f0c85a")

## Uma fala por linha, no formato "Nome: texto". O nome é o do nó do personagem.
@export_multiline var roteiro := ""
## O que o Luka pensa quando eles vão embora. Vazio = não mostra nada.
@export_multiline var pensamento := ""
## Mensagem da tela de capturado quando um deles vê o Luka.
@export var mensagem_captura := "Te viram!"
## Aviso na legenda quando o Luka está longe demais para entender. Vazio = sem aviso.
## Só aparece com "pedacos_de_longe" desligado.
@export var aviso_murmurio := "(vozes abafadas)"
## Falas ditas alto quando eles chegam, antes da conversa: o Luka ouve de qualquer
## canto, mesmo longe. Não entram no livro. Mesmo formato do roteiro. Vazio = nada.
## Servem para puxar a atenção para a conversa (teste de 30/11: ninguém sabia que
## tinha que ouvir). Rascunho do Claude.
@export_multiline var abertura_alta := ""
## Nó com Marker2D filhos: o caminho por onde eles vão embora no fim.
@export var caminho_saida: Node2D
## Trecho do livro que esta conversa faz voltar (o "Id" do trecho no capítulo).
## Vazio = a conversa não aparece no livro.
@export var id_livro := "conversa"
## Desligado = os personagens começam fora da cena e só aparecem com chegar()
## (no porão, quando o Luka acha a escotilha trancada, já com a carta lida).
@export var comeca_ativa := true
## Parte das falas que o Luka precisa ter ouvido para a conversa entrar no livro
## (0,8 = uns 80%; com 12 falas, 10). Quem ouvir menos fica sem a anotação.
@export_range(0.0, 1.0) var parte_para_o_livro := 0.8
## Uma fala conta como ouvida se o Luka ficou dentro da escuta por esta parte dela.
@export_range(0.0, 1.0) var parte_da_fala := 0.5
## No livro, no lugar das falas que o Luka não ouviu.
@export var fala_perdida := "(...)"

@export_group("Escuta")
## Até aqui o Luka entende o que eles dizem (círculo azul forte no editor).
@export var alcance_escuta := 88.0:
	set(valor):
		alcance_escuta = valor
		queue_redraw()
## Até aqui o Luka só ouve um murmúrio: aparece "..." em cima deles (círculo fraco).
@export var alcance_murmurio := 176.0:
	set(valor):
		alcance_murmurio = valor
		queue_redraw()
## No murmúrio, a legenda mostra pedaços da fala de verdade (as palavras mais
## compridas), mais pedaços quanto mais perto. A conversa continua pausada até ele
## entrar no círculo de escuta. Desligado = só o aviso_murmurio, como antes.
@export var pedacos_de_longe := true
## Parte das palavras que dá para entender na borda do murmúrio (longe) e na borda
## da escuta (perto). 0 = nenhuma, 1 = todas.
@export_range(0.0, 1.0) var entende_longe := 0.2
@export_range(0.0, 1.0) var entende_perto := 0.6
## Lugares a mais onde também dá para escutar (Marker2D filhos deste nó com o nome
## começando por "Escuta"), cada um com este alcance. No porão: o vão (15,6), onde
## todo mundo se escondia sem ouvir (teste de 30/11).
@export var alcance_escuta_extra := 26.0:
	set(valor):
		alcance_escuta_extra = valor
		queue_redraw()

@export_group("Tempo")
## Cada fala fica na tela por tempo_base + tempo_por_letra × número de letras.
@export var tempo_base := 1.4
@export var tempo_por_letra := 0.045
## Segundos que o pensamento do Luka fica na tela.
@export var tempo_pensamento := 4.5
## Segundos entre um personagem sair (ou chegar) e o próximo ir atrás.
@export var intervalo_saida := 0.6
@export var velocidade_saida := 40.0

enum Estado { ESPERANDO, CHEGANDO, CONVERSANDO, SAINDO, ACABOU }

var estado := Estado.CONVERSANDO
var indice := 0           # fala atual
var _falas: Array[Dictionary] = []
var _tempo_fala := 0.0
var _luka: Node2D
var _legenda: Node
var _falante: Node = null
var _faltam_chegar := 0
var _abertura: Array[Dictionary] = []
var _tocando_abertura := false
var _tempo_ouvindo := 0.0          # quanto da fala atual o Luka passou dentro da escuta
var ouvidas: Array[int] = []       # índices das falas que o Luka ouviu


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_falas = _ler_roteiro(roteiro)
	_abertura = _ler_roteiro(abertura_alta)
	_legenda = LEGENDA.instantiate()
	add_child(_legenda)
	if _falas.is_empty():
		estado = Estado.ACABOU
	elif not comeca_ativa:
		estado = Estado.ESPERANDO
		for npc in _personagens():
			npc.ausente()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if estado != Estado.CONVERSANDO and estado != Estado.CHEGANDO:
		return
	if _luka == null:
		_luka = get_tree().get_first_node_in_group("jogador")
		if _luka == null:
			return

	# 1. Alguém viu o Luka? Desconfiados param de conversar.
	var desconfiado := false
	for npc in _personagens():
		if npc.atualizar_visao(delta, _luka):
			_pegaram_o_luka()
			return
		if npc.suspeita > 0.0:
			desconfiado = true
	if estado == Estado.CHEGANDO or _tocando_abertura:
		return  # descendo, ou ainda nas falas altas: enxergam, mas a conversa não anda

	# 2. Desconfiados param de conversar (a fala espera; volta quando a desconfiança some)
	if desconfiado:
		_parar_de_falar()
		_legenda.esconder()
		for npc in _personagens():
			npc.mostrar_murmurio(false)
		return

	# 3. A fala atual anda sozinha. O que o Luka entende depende de onde ele está.
	var fala := _falas[indice]
	_marcar_falante(fala)
	var distancia := _distancia_de_escuta(_luka.global_position)
	var ouvindo := distancia <= alcance_escuta
	var murmurando := distancia <= alcance_murmurio and not ouvindo
	for npc in _personagens():
		npc.mostrar_murmurio(murmurando)
	if ouvindo:
		_legenda.mostrar(_nome_de(fala), _cor_de(fala), fala["texto"])
		_tempo_ouvindo += delta
	elif murmurando and pedacos_de_longe:
		_falar_de_longe(fala, distancia)
	elif murmurando and aviso_murmurio != "":
		_legenda.mostrar_aviso(aviso_murmurio)
	else:
		_legenda.esconder()

	_tempo_fala += delta
	var duracao := _duracao(fala)
	if _tempo_fala >= duracao:
		if _tempo_ouvindo >= duracao * parte_da_fala and not ouvidas.has(indice):
			ouvidas.append(indice)
			ouviu.emit(indice)
		_tempo_fala = 0.0
		_tempo_ouvindo = 0.0
		indice += 1
		avancou.emit(indice)
		if indice >= _falas.size():
			_terminar()


func _duracao(fala: Dictionary) -> float:
	var texto: String = fala["texto"]
	return tempo_base + tempo_por_letra * texto.length()


## Quantas falas o Luka precisa ter ouvido para a conversa entrar no livro.
func falas_para_o_livro() -> int:
	return ceili(_falas.size() * parte_para_o_livro - 0.001)


## Os personagens descem pelo caminho_saida ao contrário, um atrás do outro, até o
## lugar de cada um. Quando todos chegam, a conversa começa.
func chegar() -> void:
	if estado != Estado.ESPERANDO:
		return
	estado = Estado.CHEGANDO
	var pontos := _pontos_do_caminho()
	pontos.reverse()
	var lista := _personagens()
	_faltam_chegar = lista.size()
	for i in lista.size():
		_chegar_um(lista[i], pontos)
		if i < lista.size() - 1:
			await create_tween().tween_interval(intervalo_saida).finished


func _chegar_um(npc: Node, pontos: Array[Vector2]) -> void:
	await npc.chegar(pontos, velocidade_saida)
	_faltam_chegar -= 1
	if _faltam_chegar <= 0 and estado == Estado.CHEGANDO:
		estado = Estado.CONVERSANDO
		_tocar_abertura()


## As falas altas da chegada: aparecem de qualquer distância, uma depois da outra.
## Se alguém pegar o Luka no meio, param.
func _tocar_abertura() -> void:
	if _abertura.is_empty():
		return
	_tocando_abertura = true
	for fala in _abertura:
		if estado != Estado.CONVERSANDO:
			break
		_falar(fala)
		var texto: String = fala["texto"]
		await create_tween().tween_interval(tempo_base + tempo_por_letra * texto.length()).finished
	if estado == Estado.CONVERSANDO:
		_parar_de_falar()
		_legenda.esconder()
	_tocando_abertura = false


## A conversa já tinha começado antes de o Luka ser pego: eles já estão no lugar e
## continuam da fala onde pararam. As falas que ele já tinha ouvido continuam valendo.
func comecar_do(indice_salvo: int, ouvidas_salvas: Array = []) -> void:
	if _falas.is_empty():
		return
	indice = clampi(indice_salvo, 0, _falas.size() - 1)
	ouvidas.clear()
	for i in ouvidas_salvas:
		ouvidas.append(int(i))
	_tempo_fala = 0.0
	_tempo_ouvindo = 0.0
	for npc in _personagens():
		npc.no_lugar()
	estado = Estado.CONVERSANDO


## A conversa já foi ouvida inteira: eles já subiram.
func ja_acabou() -> void:
	estado = Estado.ACABOU
	_calar()
	for npc in _personagens():
		npc.ausente()


func _pontos_do_caminho() -> Array[Vector2]:
	var pontos: Array[Vector2] = []
	if caminho_saida:
		for marcador in caminho_saida.get_children():
			if marcador is Node2D:
				pontos.append(marcador.global_position)
	return pontos


## Distância até o lugar de escuta mais perto: o centro da conversa ou um dos
## lugares extras (quem está dentro de um lugar extra conta como dentro do círculo).
func _distancia_de_escuta(ponto: Vector2) -> float:
	var distancia := global_position.distance_to(ponto)
	for extra in _lugares_extras():
		if extra.global_position.distance_to(ponto) <= alcance_escuta_extra:
			return minf(distancia, alcance_escuta)
	return distancia


func _lugares_extras() -> Array[Node2D]:
	var lista: Array[Node2D] = []
	for filho in get_children():
		if filho is Marker2D and String(filho.name).begins_with("Escuta"):
			lista.append(filho)
	return lista


func _personagens() -> Array[Node]:
	var lista: Array[Node] = []
	for filho in get_children():
		if filho.has_method("atualizar_visao"):
			lista.append(filho)
	return lista


func _ler_roteiro(texto: String) -> Array[Dictionary]:
	var falas: Array[Dictionary] = []
	for bruta in texto.split("\n", false):
		var linha := bruta.strip_edges()
		var dois_pontos := linha.find(":")
		if dois_pontos <= 0:
			continue
		var quem := linha.substr(0, dois_pontos).strip_edges()
		falas.append({
			"quem": quem,
			"texto": linha.substr(dois_pontos + 1).strip_edges(),
			"npc": get_node_or_null(quem),
		})
	return falas


func _falar(fala: Dictionary) -> void:
	_marcar_falante(fala)
	_legenda.mostrar(_nome_de(fala), _cor_de(fala), fala["texto"])


## Quem fala balança 1 pixel (mesmo com o Luka longe: eles estão conversando).
func _marcar_falante(fala: Dictionary) -> void:
	var npc: Node = fala["npc"]
	if _falante != npc:
		if _falante:
			_falante.falando = false
		_falante = npc
	if npc:
		npc.falando = true


func _nome_de(fala: Dictionary) -> String:
	var npc: Node = fala["npc"]
	return npc.nome if npc else fala["quem"]


func _cor_de(fala: Dictionary) -> Color:
	var npc: Node = fala["npc"]
	return npc.cor_nome if npc else Color.WHITE


## De longe: o nome de quem fala e só alguns pedaços da fala, em cinza.
func _falar_de_longe(fala: Dictionary, distancia: float) -> void:
	var nome := _nome_de(fala)
	var cor := _cor_de(fala)
	var longe := clampf(inverse_lerp(alcance_escuta, alcance_murmurio, distancia), 0.0, 1.0)
	var fracao := lerpf(entende_perto, entende_longe, longe)
	_legenda.mostrar(nome, cor, "[color=#9a94a8]%s[/color]" % pedacos(fala["texto"], fracao))


## Deixa só uma parte das palavras (as mais compridas, que carregam o assunto) e troca
## o resto por "...". A mesma fração dá sempre as mesmas palavras (não fica piscando).
static func pedacos(texto: String, fracao: float) -> String:
	var palavras := texto.split(" ", false)
	if palavras.is_empty():
		return "..."
	var quantas := clampi(roundi(palavras.size() * fracao), 1, palavras.size())
	var ordem := range(palavras.size())
	ordem.sort_custom(func(a: int, b: int) -> bool:
		var pa := _peso(palavras[a]) + a * 0.001
		var pb := _peso(palavras[b]) + b * 0.001
		return pa > pb)
	var fica := {}
	for i in quantas:
		fica[ordem[i]] = true
	var partes: PackedStringArray = []
	var cortou := false
	for i in palavras.size():
		if fica.has(i):
			partes.append(palavras[i])
			cortou = false
		elif not cortou:
			partes.append("...")
			cortou = true
	return " ".join(partes)


static func _peso(palavra: String) -> float:
	var limpa := palavra
	for sinal in [",", ".", "?", "!", ":", ";", "“", "”", "\""]:
		limpa = limpa.replace(sinal, "")
	return float(limpa.length())


func _calar() -> void:
	_parar_de_falar()
	_legenda.esconder()


func _parar_de_falar() -> void:
	if _falante:
		_falante.falando = false
		_falante = null


func _terminar() -> void:
	estado = Estado.SAINDO
	_calar()
	for npc in _personagens():
		npc.mostrar_murmurio(false)
	var entrou := ouvidas.size() >= falas_para_o_livro()
	if entrou:
		Livro.registrar(id_livro, {"tipo": "conversa", "falas": _falas_para_o_livro()})
	acabou.emit()
	if entrou:
		ouvida.emit()

	var pontos := _pontos_do_caminho()
	var lista := _personagens()
	for i in lista.size():
		if i < lista.size() - 1:
			lista[i].sair(pontos, velocidade_saida)  # sem esperar: o próximo vai logo atrás
			await create_tween().tween_interval(intervalo_saida).finished
		else:
			await lista[i].sair(pontos, velocidade_saida)
	estado = Estado.ACABOU

	if entrou and pensamento.strip_edges() != "":
		_legenda.mostrar("Luka", COR_LUKA, pensamento.strip_edges())
		await create_tween().tween_interval(tempo_pensamento).finished
		_legenda.esconder()


## Cópia das falas (nome, cor e texto) para o livro mostrar a transcrição.
## As que o Luka não ouviu ficam como fala_perdida.
func _falas_para_o_livro() -> Array:
	var copia := []
	for i in _falas.size():
		var fala := _falas[i]
		copia.append({
			"nome": _nome_de(fala),
			"cor": _cor_de(fala).to_html(false),
			"texto": fala["texto"] if ouvidas.has(i) else fala_perdida,
		})
	return copia


func _pegaram_o_luka() -> void:
	estado = Estado.ACABOU
	_calar()
	for npc in _personagens():
		npc.mostrar_murmurio(false)
	if get_tree().get_first_node_in_group("tela_capturado") == null:
		var tela := TELA_CAPTURADO.instantiate()
		tela.mensagem = mensagem_captura
		get_tree().current_scene.add_child(tela)


# --- Só no editor --------------------------------------------------------

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	draw_arc(Vector2.ZERO, alcance_escuta, 0.0, TAU, 64, Color(0.43, 0.75, 1.0, 0.9), 1.0)
	draw_arc(Vector2.ZERO, alcance_murmurio, 0.0, TAU, 64, Color(0.43, 0.75, 1.0, 0.35), 1.0)
	for extra in _lugares_extras():
		draw_arc(extra.position, alcance_escuta_extra, 0.0, TAU, 32, Color(0.43, 0.75, 1.0, 0.9), 1.0)
