extends Node2D
## O porão em 3 atos:
## 1. Aprender: o Luka cai no cantinho, o vigia vem ver o barulho, e ele acha a carta.
## 2. Pressão: a escotilha abre, o Bento e o Quim descem para o monte de carvão e o
##    Luka escuta a conversa desviando do vigia.
## 3. Prova final: eles sobem, a escotilha fica aberta e é só chegar na escada.
## Quem diz em que ato a fase está é o livro: carta lida = eles já desceram; conversa
## ouvida = já subiram. Ser pego não desfaz o que o mundo já fez; só o Luka volta para
## o cantinho e o vigia para a patrulha (regra "o livro nunca esquece").

const SOM_QUEDA := preload("res://assets/sons/queda.wav")
const CHAVE_QUEDA := "porao_caiu"
const CHAVE_CONVERSA := "porao_conversa"

@export var luka: CharacterBody2D
@export var guarda: CharacterBody2D
@export var carta: Area2D
@export var conversa: Node2D
@export var escada: Area2D
## Onde o Luka recomeça se for pego no ato 2 (onde esse ato começa: na carta).
## Vazio = no cantinho. Do cantinho, a escuta segura fica a 3 passos e ser pego
## viraria atalho.
@export var recomeco_ato_2: Node2D

@export_group("Queda")
## Onde a caixa tomba quando o Luka despenca no porão (o vigia vem ver).
@export var barulho_queda: Node2D
## Garrafa que rola das caixas com a queda (e fica caída depois).
@export var garrafa: Sprite2D
## Ponto da patrulha onde o vigia está quando o Luka cai (1 = primeiro ponto).
@export var ponto_do_vigia := 4
## O que o vigia grita quando ouve a queda.
@export var grito := "Quem tá aí?!"
## A queda só acontece na primeira vez. Depois de ser pego, o Luka já começa no
## cantinho, sem barulho, e o vigia na patrulha. Desligado = toda vez.
@export var queda_so_na_primeira_vez := true


func _ready() -> void:
	conversa.avancou.connect(_conversa_avancou)
	if Livro.foi_descoberto("conversa"):
		conversa.ja_acabou()  # ato 3: eles já subiram e deixaram a escotilha aberta
		escada.abrir(false)
	elif Livro.foi_descoberto("carta"):
		conversa.comecar_do(Livro.lembrado(CHAVE_CONVERSA, 0))  # ato 2
		escada.abrir(false)
		if recomeco_ato_2:
			_colocar_luka(recomeco_ato_2.global_position)
	else:
		carta.lida.connect(_carta_lida)  # ato 1

	var ja_caiu: bool = Livro.lembrado(CHAVE_QUEDA, false)
	if ja_caiu and queda_so_na_primeira_vez:
		garrafa.visible = true  # caída desde a primeira vez
	else:
		_queda()


func _colocar_luka(posicao: Vector2) -> void:
	luka.global_position = posicao
	var camera := luka.get_node_or_null("Camera2D") as Camera2D
	if camera:
		camera.reset_smoothing()  # sem a câmera atravessar o porão


func _conversa_avancou(indice: int) -> void:
	Livro.lembrar(CHAVE_CONVERSA, indice)


func _carta_lida() -> void:
	escada.abrir()  # barulho e luz lá em cima: alguém vai descer
	await create_tween().tween_interval(1.0).finished
	conversa.chegar()


func _queda() -> void:
	Livro.lembrar(CHAVE_QUEDA, true)
	guarda.comecar_no_ponto(ponto_do_vigia - 1)

	# O Luka despenca do alto no cantinho
	var sprite := luka.get_node("AnimatedSprite2D") as Node2D
	sprite.position.y = -48.0
	var cair := create_tween()
	cair.tween_property(sprite, "position:y", 0.0, 0.28) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await cair.finished

	var som := AudioStreamPlayer2D.new()
	som.stream = SOM_QUEDA
	add_child(som)
	som.global_position = barulho_queda.global_position
	som.play()
	_garrafa_rola()
	guarda.ouvir_barulho(barulho_queda.global_position)
	await create_tween().tween_interval(0.35).finished
	guarda.gritar(grito)


func _garrafa_rola() -> void:
	var fim := garrafa.position
	var giro := garrafa.rotation
	garrafa.position = fim + Vector2(-4, 20)  # em cima da pilha de caixas
	garrafa.rotation = 0.0
	garrafa.visible = true
	var rolar := create_tween().set_parallel()
	rolar.tween_property(garrafa, "position:x", fim.x, 0.45)
	rolar.tween_property(garrafa, "position:y", fim.y, 0.45) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	rolar.tween_property(garrafa, "rotation", giro, 0.45)
