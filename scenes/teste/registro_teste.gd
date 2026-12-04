extends Node
## Registro dos testes com jogadores. Não aparece na tela: anota o que acontece na
## partida e grava em user://testes/ (no editor: Projeto → Abrir Pasta de Dados do
## Usuário). Fica um .txt por testador e uma linha por testador no resumo.csv (abre
## no Excel ou no Planilhas).
## Começa quando alguém preenche a ficha (scenes/teste/ficha_teste.tscn), que cria
## este nó na raiz. Jogando pela F6, sem a ficha, nada é gravado.
## Durante o teste: F9 anota que o professor ajudou; F10 encerra este testador e
## volta para a ficha.
## Grava a cada coisa que acontece: se o jogo fechar no meio, o que já aconteceu fica.

const PASTA := "user://testes/"
const RESUMO := "user://testes/resumo.csv"
const FICHA := "res://scenes/teste/ficha_teste.tscn"
const TELA_CAPTURADO := "res://scenes/ui/tela_capturado.tscn"
const TELA_FIM := "res://scenes/ui/tela_fase_concluida.tscn"
const TELA_LIVRO := "res://scenes/livro/tela_livro.tscn"
const TILE := 32.0
## Marca no começo do csv para o Excel mostrar os acentos certos.
const BOM := "\uFEFF"
const INVESTIGANDO := 1  # Estado.INVESTIGANDO do vigia

## A ficha foi usada nesta sessão: "Jogar de novo" volta para ela (próximo testador).
var em_teste := false
## Tem alguém jogando agora.
var ativo := false

var nome := ""
var idade := 0
var _id := ""
var _arquivo := ""
var _data := ""
var _inicio := 0
var _fim := -1
var _resultado := "em andamento"
var _eventos: Array[Dictionary] = []
var _marcos := {}            # carta, escotilha, chamados, murmurio, primeira_fala, conversa, anotacao, fim
var _pegos: Array[Dictionary] = []
var _por_pouco := {"vigia": 0, "carvoeiros": 0}
var _ajudas := 0
var _livro_aberto := 0
var _escotilha := 0
var _carvoes := 0
var _distracoes := 0
var _ultimo_salvo := 0

# O que está sendo observado na fase atual (zera a cada recomeço)
var _cena: Node
var _cena_desde := 0
var _luka: Node
var _carvao_mao: Node = null
var _carvao_no_ar: Node = null
var _carvao_caiu_em := -100000
var _carvao_caiu_onde := Vector2.INF
var _estado_vigia := 0
var _vigia_desconfiou := false
var _npc_desconfiou := {}

var _ouvidas_anotadas := 0
var _total_falas_cache := 12

var _aviso: Label
var _aviso_id := 0
var _ato_cache := 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # anota e ouve F9/F10 até com o jogo pausado
	get_tree().node_added.connect(_no_adicionado)
	_criar_aviso()


## Começa a anotar um testador novo (chamado pela ficha).
func comecar(nome_testador: String, idade_testador: int) -> void:
	em_teste = true
	ativo = true
	nome = nome_testador
	idade = idade_testador
	_inicio = Time.get_ticks_msec()
	_fim = -1
	_resultado = "em andamento"
	_eventos.clear()
	_marcos.clear()
	_pegos.clear()
	_por_pouco = {"vigia": 0, "carvoeiros": 0}
	_ajudas = 0
	_livro_aberto = 0
	_escotilha = 0
	_carvoes = 0
	_distracoes = 0
	_ouvidas_anotadas = 0
	_cena = null
	var agora := Time.get_datetime_dict_from_system()
	_data = "%02d/%02d/%04d %02d:%02d" % [agora.day, agora.month, agora.year, agora.hour, agora.minute]
	_id = "%04d-%02d-%02d_%02d-%02d-%02d-%03d" % [agora.year, agora.month, agora.day, agora.hour,
			agora.minute, agora.second, Time.get_ticks_msec() % 1000]
	DirAccess.make_dir_recursive_absolute(PASTA)
	_arquivo = PASTA + _id + "_" + nome.validate_filename() + ".txt"
	_anotar("começou (ato 1)")
	print("Teste de ", nome, " sendo gravado em: ", ProjectSettings.globalize_path(_arquivo))


## Volta para a ficha, para o próximo testador.
func ir_para_ficha() -> void:
	get_tree().paused = false
	Livro.zerar()
	get_tree().change_scene_to_file(FICHA)


func _process(_delta: float) -> void:
	if not ativo:
		return
	if get_tree().current_scene != _cena:
		_cena_nova()
	_conferir_livro()
	_observar_luka()
	_observar_vigia()
	_observar_carvoeiros()
	if Time.get_ticks_msec() - _ultimo_salvo > 15000:
		_salvar()  # mantém o tempo total em dia mesmo sem acontecer nada


func _input(evento: InputEvent) -> void:
	if not ativo or not evento is InputEventKey:
		return
	var tecla := evento as InputEventKey
	if not tecla.pressed or tecla.echo:
		return
	if tecla.keycode == KEY_F9:
		_ajudas += 1
		_anotar("o professor ajudou", true)
		_mostrar_aviso("ajuda anotada")
		get_viewport().set_input_as_handled()
	elif tecla.keycode == KEY_F10:
		get_viewport().set_input_as_handled()
		_terminar("não terminou: encerrado pelo professor no ato %d" % _ato())
		ir_para_ficha()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and ativo:
		_terminar("não terminou: fechou o jogo no ato %d" % _ato())


func _exit_tree() -> void:
	if ativo:
		_terminar("não terminou: fechou o jogo no ato %d" % _ato())


# --- Observando a partida ------------------------------------------------

func _cena_nova() -> void:
	_cena = get_tree().current_scene
	_cena_desde = Time.get_ticks_msec()
	_luka = null
	_carvao_mao = null
	_carvao_no_ar = null
	_estado_vigia = 0
	_vigia_desconfiou = false
	_npc_desconfiou.clear()


func _conferir_livro() -> void:
	if not is_instance_valid(Livro):
		return
	_marcar("carta", Livro.foi_descoberto("carta"), "leu a carta")
	_marcar("escotilha", Livro.lembrado("porao_achou_trancada", false), "achou a escotilha trancada")
	_marcar("chamados", Livro.lembrado("porao_carvoeiros_desceram", false),
			"os carvoeiros foram chamados (começa o ato 2)")
	var ouvidas := _falas_ouvidas()
	if ouvidas > _ouvidas_anotadas:
		_ouvidas_anotadas = ouvidas
		_anotar("ouviu uma fala da conversa (%d de %d)" % [ouvidas, _total_falas()], true)
	_marcar("primeira_fala", ouvidas > 0, "ouviu a primeira fala da conversa")
	_marcar("conversa", _conversa_acabou(), "a conversa acabou e os carvoeiros subiram (começa o ato 3)")
	_marcar("anotacao", Livro.foi_descoberto("conversa"), "a conversa entrou no livro")


func _falas_ouvidas() -> int:
	var lista: Variant = Livro.lembrado("porao_falas_ouvidas", [])
	return (lista as Array).size() if lista is Array else 0


func _conversa_acabou() -> bool:
	return Livro.lembrado("porao_conversa_acabou", false) or Livro.foi_descoberto("conversa")


func _total_falas() -> int:
	var conversa := _cena.get_node_or_null("Conversa") if _cena else null
	if conversa and conversa.get("roteiro") != null:
		_total_falas_cache = String(conversa.get("roteiro")).strip_edges().split("\n", false).size()
	return _total_falas_cache


func _marcar(chave: String, aconteceu: bool, texto: String) -> void:
	if aconteceu and not _marcos.has(chave):
		_marcos[chave] = _agora()
		_anotar(texto)


func _observar_luka() -> void:
	if _luka == null or not is_instance_valid(_luka):
		_luka = get_tree().get_first_node_in_group("jogador")
		_carvao_mao = null
		if _luka == null:
			return
	var na_mao: Variant = _luka.get("carvao_na_mao")
	if na_mao != null and is_instance_valid(na_mao):
		if _carvao_mao == null:
			_anotar("pegou um carvão", true)
		_carvao_mao = na_mao
	elif _carvao_mao != null:
		# Soltou o carvão da mão: jogou
		_carvoes += 1
		_carvao_no_ar = _carvao_mao if is_instance_valid(_carvao_mao) else null
		_carvao_mao = null
		_anotar("jogou o carvão", true)
	if _carvao_no_ar != null:
		if not is_instance_valid(_carvao_no_ar):
			_carvao_no_ar = null
		elif not _carvao_no_ar.get("voando"):
			_carvao_caiu_em = Time.get_ticks_msec()
			_carvao_caiu_onde = _carvao_no_ar.global_position
			_carvao_no_ar = null


func _observar_vigia() -> void:
	var vigia := get_tree().get_first_node_in_group("guardas")
	if vigia == null:
		return
	var estado: int = vigia.get("estado")
	if estado == INVESTIGANDO and _estado_vigia != INVESTIGANDO:
		var ponto: Vector2 = vigia.get("ponto_barulho")
		if Time.get_ticks_msec() - _carvao_caiu_em < 500 and ponto.distance_to(_carvao_caiu_onde) < 6.0:
			_distracoes += 1
			_anotar("o vigia foi ver o barulho do carvão")
		elif Time.get_ticks_msec() - _cena_desde < 2000:
			_anotar("o vigia foi ver o barulho da queda")
		else:
			_anotar("o vigia foi conferir onde viu o Luka")
	_estado_vigia = estado
	var suspeita: float = vigia.get("suspeita")
	if suspeita >= 0.5:
		_vigia_desconfiou = true
	elif _vigia_desconfiou and suspeita <= 0.05:
		_vigia_desconfiou = false
		_por_pouco["vigia"] += 1
		_anotar("escapou por pouco do vigia", true)


func _observar_carvoeiros() -> void:
	var conversa := _cena.get_node_or_null("Conversa") if _cena else null
	if conversa == null:
		return
	# Conversando e com o Luka ao alcance das vozes (o "..." ou já entendendo)
	if conversa.get("estado") == 2 and _luka and is_instance_valid(_luka):
		var alcance: float = conversa.get("alcance_murmurio")
		if (conversa as Node2D).global_position.distance_to((_luka as Node2D).global_position) <= alcance:
			_marcar("murmurio", true, "chegou perto dos carvoeiros (ao alcance das vozes)")
	for npc in conversa.get_children():
		if not npc.has_method("atualizar_visao"):
			continue
		var suspeita: float = npc.get("suspeita")
		var chave := String(npc.name)
		if suspeita >= 0.5:
			_npc_desconfiou[chave] = true
		elif _npc_desconfiou.get(chave, false) and suspeita <= 0.05:
			_npc_desconfiou[chave] = false
			_por_pouco["carvoeiros"] += 1
			_anotar("escapou por pouco do %s" % chave, true)


func _no_adicionado(no: Node) -> void:
	if not ativo:
		return
	match no.scene_file_path:
		TELA_CAPTURADO:
			var mensagem := String(no.get("mensagem")).to_lower()
			var quem := "vigia" if "vigia" in mensagem else ("carvoeiros" if "carvoeiro" in mensagem else "?")
			var onde := _tile()
			_pegos.append({"t": _agora(), "quem": quem, "onde": onde, "ato": _ato()})
			_vigia_desconfiou = false
			_npc_desconfiou.clear()
			_anotar("pego pelos carvoeiros" if quem == "carvoeiros" else "pego pelo vigia", true)
		TELA_FIM:
			_marcos["fim"] = _agora()
			_anotar("subiu a escada: terminou a fase")
			_terminar("terminou")
		TELA_LIVRO:
			_livro_aberto += 1
			_anotar("abriu o livro")
	if no.has_signal("encontrou_trancada"):
		no.connect("encontrou_trancada", _achou_trancada)


func _achou_trancada() -> void:
	if not ativo:
		return
	_escotilha += 1
	if _escotilha > 1:
		_anotar("tentou a escotilha de novo (trancada)", true)


# --- Anotando e gravando -------------------------------------------------

func _anotar(texto: String, com_lugar := false) -> void:
	var evento := {"t": _agora(), "texto": texto, "ato": _ato()}
	if com_lugar:
		evento["onde"] = _tile()
	_eventos.append(evento)
	_salvar()


func _terminar(resultado: String) -> void:
	if not ativo:
		return
	_fim = _agora()
	_resultado = resultado
	_salvar()
	ativo = false
	print("Teste de ", nome, " gravado: ", resultado)


func _agora() -> int:
	return Time.get_ticks_msec() - _inicio


func _ato() -> int:
	if is_instance_valid(Livro):  # fechando o jogo, o livro pode já ter saído
		if _conversa_acabou():
			_ato_cache = 3
		elif Livro.lembrado("porao_carvoeiros_desceram", false):
			_ato_cache = 2
		else:
			_ato_cache = 1
	return _ato_cache


func _tile() -> String:
	var luka := get_tree().get_first_node_in_group("jogador") as Node2D
	if luka == null:
		return "?"
	return "(%d,%d)" % [floori(luka.global_position.x / TILE), floori(luka.global_position.y / TILE)]


static func _tempo(ms: int) -> String:
	if ms < 0:
		return "—"
	var s := int(ms / 1000.0)
	return "%d:%02d" % [floori(s / 60.0), s % 60]


static func _tempo_csv(ms: int) -> String:
	if ms < 0:
		return ""
	var s := int(ms / 1000.0)
	return "%dm%02ds" % [floori(s / 60.0), s % 60]


func _marco(chave: String) -> int:
	return _marcos.get(chave, -1)


func _entre(de: String, ate: String) -> int:
	var a := _marco(de) if de != "" else 0
	var b := _marco(ate)
	return b - a if a >= 0 and b >= 0 else -1


func _total() -> int:
	return _fim if _fim >= 0 else _agora()


func _salvar() -> void:
	if _arquivo == "":
		return
	_ultimo_salvo = Time.get_ticks_msec()
	var f := FileAccess.open(_arquivo, FileAccess.WRITE)
	if f:
		f.store_string(_relatorio())
		f.close()
	_salvar_resumo()


func _relatorio() -> String:
	var l: PackedStringArray = []
	l.append("TESTE DO PORÃO — Luka: Guerra do Paraguai")
	l.append("Data: %s" % _data)
	l.append("Testador: %s, %d anos" % [nome, idade])
	l.append("")
	if _resultado == "terminou":
		l.append("Resultado: terminou em %s" % _tempo(_total()))
	elif _resultado == "em andamento":
		l.append("Resultado: em andamento (%s até agora)" % _tempo(_total()))
	else:
		l.append("Resultado: %s, depois de %s" % [_resultado, _tempo(_total())])
	var pv := _pegos.filter(func(p): return p.quem == "vigia").size()
	var pc := _pegos.filter(func(p): return p.quem == "carvoeiros").size()
	l.append("Vezes que foi pego: %d (vigia: %d, carvoeiros: %d)" % [_pegos.size(), pv, pc])
	l.append("Ajudas do professor (F9): %d" % _ajudas)
	l.append("Escapou por pouco: %d (vigia: %d, carvoeiros: %d)" % [
			_por_pouco.vigia + _por_pouco.carvoeiros, _por_pouco.vigia, _por_pouco.carvoeiros])
	l.append("")
	l.append("Tempo em cada ato:")
	l.append("  Ato 1, da queda até chamar os carvoeiros: %s" % _tempo(_entre("", "chamados")))
	l.append("  Ato 2, dos carvoeiros até o fim da conversa: %s" % _tempo(_entre("chamados", "conversa")))
	l.append("  Ato 3, da conversa até a saída: %s" % _tempo(_entre("conversa", "fim")))
	l.append("")
	l.append("Quando aconteceu:")
	l.append("  Leu a carta: %s" % _tempo(_marco("carta")))
	if _livro_aberto > 0:
		var primeiro := _eventos.filter(func(e): return e.texto == "abriu o livro")
		l.append("  Abriu o livro (Tab): %d vez(es), a primeira em %s" % [_livro_aberto, _tempo(primeiro[0].t)])
	else:
		l.append("  Abriu o livro (Tab): nunca")
	l.append("  Achou a escotilha trancada: %s (chegou nela trancada %d vez(es))" % [_tempo(_marco("escotilha")), _escotilha])
	l.append("  Chegou perto dos carvoeiros (ao alcance das vozes): %s" % _tempo(_marco("murmurio")))
	l.append("  Ouviu a primeira fala da conversa: %s" % _tempo(_marco("primeira_fala")))
	l.append("  Fim da conversa (os carvoeiros subiram): %s" % _tempo(_marco("conversa")))
	l.append("  Falas da conversa que ouviu: %d de %d" % [_ouvidas_anotadas, _total_falas_cache])
	l.append("  A conversa entrou no livro: %s" % _tempo(_marco("anotacao")))
	l.append("")
	l.append("Carvão: jogou %d vez(es); o vigia foi ver o barulho %d vez(es)" % [_carvoes, _distracoes])
	if not _pegos.is_empty():
		l.append("")
		l.append("Onde foi pego:")
		for p in _pegos:
			l.append("  %s  %s, em %s, ato %d" % [_tempo(p.t), p.quem, p.onde, p.ato])
	l.append("")
	l.append("Linha do tempo (tempo de relógio desde a ficha; posições em tiles, coluna e linha):")
	for e in _eventos:
		var linha := "  %5s  %s" % [_tempo(e.t), e.texto]
		if e.has("onde"):
			linha += ", em %s" % e.onde
		l.append(linha)
	l.append("")
	return "\n".join(l)


func _linha_resumo() -> String:
	var pv := _pegos.filter(func(p): return p.quem == "vigia").size()
	var pc := _pegos.filter(func(p): return p.quem == "carvoeiros").size()
	var primeiro_livro := -1
	for e in _eventos:
		if e.texto == "abriu o livro":
			primeiro_livro = e.t
			break
	var campos := [
		_id, _data.split(" ")[0], _data.split(" ")[1], nome.replace(";", ","), str(idade), _resultado,
		_tempo_csv(_total()), str(_pegos.size()), str(pv), str(pc), str(_ajudas),
		str(_por_pouco.vigia + _por_pouco.carvoeiros),
		_tempo_csv(_entre("", "chamados")), _tempo_csv(_entre("chamados", "conversa")),
		_tempo_csv(_entre("conversa", "fim")),
		_tempo_csv(_marco("carta")), str(_livro_aberto), _tempo_csv(primeiro_livro),
		_tempo_csv(_marco("escotilha")), str(_escotilha), _tempo_csv(_marco("murmurio")),
		_tempo_csv(_marco("primeira_fala")), _tempo_csv(_marco("conversa")),
		str(_carvoes), str(_distracoes),
		str(_ouvidas_anotadas), _tempo_csv(_marco("anotacao")),
	]
	return ";".join(PackedStringArray(campos))


func _salvar_resumo() -> void:
	var cabecalho := "id;data;hora;nome;idade;resultado;tempo_total;pego;pego_vigia;pego_carvoeiros;" \
			+ "ajudas;escapou_por_pouco;ato1;ato2;ato3;leu_carta;abriu_livro;primeiro_livro;" \
			+ "achou_escotilha;vezes_na_escotilha;perto_dos_carvoeiros;primeira_fala;fim_da_conversa;" \
			+ "carvoes_jogados;vigia_foi_ver_carvao;falas_ouvidas;conversa_no_livro"
	var linhas: PackedStringArray = [cabecalho]
	if FileAccess.file_exists(RESUMO):
		var antigo := FileAccess.get_file_as_string(RESUMO).trim_prefix(BOM)
		for linha in antigo.split("\n", false):
			if linha.begins_with("id;") or linha.begins_with(_id + ";"):
				continue  # o cabeçalho e a linha deste testador são escritos de novo
			linhas.append(linha.strip_edges(false, true))
	linhas.append(_linha_resumo())
	var f := FileAccess.open(RESUMO, FileAccess.WRITE)
	if f:
		f.store_string(BOM + "\n".join(linhas) + "\n")  # BOM: o Excel mostra os acentos certos
		f.close()


# --- Aviso discreto do F9 ------------------------------------------------

func _criar_aviso() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 100
	add_child(camada)
	_aviso = Label.new()
	_aviso.position = Vector2(4, 2)
	_aviso.add_theme_font_size_override("font_size", 6)
	_aviso.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	_aviso.visible = false
	camada.add_child(_aviso)


func _mostrar_aviso(texto: String) -> void:
	_aviso_id += 1
	var este := _aviso_id
	_aviso.text = texto
	_aviso.visible = true
	await create_tween().tween_interval(1.2).finished
	if este == _aviso_id:
		_aviso.visible = false
