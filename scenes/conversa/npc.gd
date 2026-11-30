@tool
extends CharacterBody2D
## Personagem que fica parado conversando (os carvoeiros do porão).
## Pode começar fora da cena (ausente), descer até o lugar dele (chegar), já estar
## no lugar (no_lugar) e ir embora (sair). O lugar dele é onde ele está na cena.
## Monta as animações sozinho a partir da folha de sprites, no mesmo layout do Luka:
## linhas = baixo, cima, esquerda, direita; 3 quadros de 32x32 por linha.
## No editor, desenha o personagem e o cone de visão (o cone não aparece no jogo).

const LINHAS := {"down": 0, "up": 1, "left": 2, "right": 3}
const SEM_SOMBRA := preload("res://assets/luz/sem_sombra.tres")

## Folha de sprites 96x128.
@export var folha: Texture2D:
	set(valor):
		folha = valor
		queue_redraw()
## Para onde ele olha parado. O cone de visão sai para esse lado.
@export_enum("down", "up", "left", "right") var facing := "down":
	set(valor):
		facing = valor
		_parar()
## Nome na legenda. Vazio = usa o nome do nó.
@export var nome := ""
## Cor do nome na legenda.
@export var cor_nome := Color(0.89, 0.66, 0.44)
## Onde fica o cesto de carvão, em relação ao personagem.
@export var posicao_cesto := Vector2(-18, 10):
	set(valor):
		posicao_cesto = valor
		var cesto := get_node_or_null("Cesto") as Node2D
		if cesto:
			cesto.position = valor

@export_group("Visão")
## Distraídos na conversa, eles enxergam menos que o vigia (1 tile = 32).
@export var alcance := 72.0:
	set(valor):
		alcance = valor
		queue_redraw()
## Abertura total do cone de visão, em graus.
@export_range(10, 180) var angulo_visao := 90.0:
	set(valor):
		angulo_visao = valor
		queue_redraw()
## Gira o cone a partir de onde ele olha, em graus (positivo = sentido do relógio).
## Ex.: olhando para a esquerda com 45, ele vigia a diagonal de cima.
@export_range(-90, 90, 5) var giro_visao := 0.0:
	set(valor):
		giro_visao = valor
		queue_redraw()
## Segundos vendo o Luka na borda da visão até pegar. De pertinho, cai pela metade.
@export var tempo_deteccao := 0.7
## Quanto da desconfiança some por segundo quando o Luka sai da visão.
@export var esquecimento := 0.5
## Chegando (descendo a escada), se ele passa a menos disso do Luka, esbarra nele:
## é captura na hora, olhando para onde for.
@export var alcance_esbarrao := 20.0

var suspeita := 0.0      # 0 = tranquilo, 1 = pegou
var falando := false     # a conversa liga e desliga enquanto ele fala
var visao_ligada := true
var _chegando := false   # andando até o lugar dele (ver chegar)
var _pegou := false
var _relogio := 0.0
var _balao: Label        # "?" e "!"
var _murmurio: Label     # "..." quando o Luka está longe demais para entender
var posicao_casa := Vector2.ZERO  # o lugar dele na cena (onde trabalha)
var _facing_casa := "down"


func _ready() -> void:
	posicao_cesto = posicao_cesto
	if Engine.is_editor_hint():
		return
	if nome == "":
		nome = name
	posicao_casa = global_position
	_facing_casa = facing
	_montar_animacoes()
	_criar_baloes()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_relogio += delta
	# Quem está falando balança 1 pixel, para dar para ver quem fala
	var sprite := $AnimatedSprite2D as AnimatedSprite2D
	sprite.offset.y = -1.0 if falando and fmod(_relogio, 0.3) < 0.15 else 0.0
	if _murmurio.visible:
		_murmurio.modulate.a = 0.6 + 0.4 * sin(_relogio * 4.0)


# --- Visão ---------------------------------------------------------------

## Chamado pela conversa a cada quadro. Devolve true quando pega o Luka.
func atualizar_visao(delta: float, luka: Node2D) -> bool:
	if not visao_ligada or _pegou:
		return false
	if _chegando and global_position.distance_to(luka.global_position) <= alcance_esbarrao:
		_pegou_o_luka(luka)  # desceu a escada e deu de cara com ele
		return true
	if _consegue_ver(luka):
		var distancia := global_position.distance_to(luka.global_position)
		var perto := 1.0 - clampf(distancia / alcance, 0.0, 1.0)  # 1 = colado, 0 = na borda
		suspeita += delta * (1.0 + perto) / tempo_deteccao
		if suspeita >= 1.0:
			_pegou_o_luka(luka)
			return true
	else:
		suspeita = maxf(0.0, suspeita - esquecimento * delta)
	_atualizar_balao()
	return false


func _consegue_ver(luka: Node2D) -> bool:
	var ate_luka := luka.global_position - global_position
	if ate_luka.length() > alcance:
		return false
	var angulo := rad_to_deg(absf(_direcao_do_olhar().angle_to(ate_luka)))
	if angulo > angulo_visao / 2.0:
		return false
	# Parede, caixa ou outra pessoa no meio tapa a visão
	var consulta := PhysicsRayQueryParameters2D.create(global_position, luka.global_position)
	consulta.exclude = [get_rid(), (luka as CollisionObject2D).get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(consulta).is_empty()


func _direcao_do_olhar() -> Vector2:
	var base := Vector2.DOWN
	match facing:
		"up":
			base = Vector2.UP
		"left":
			base = Vector2.LEFT
		"right":
			base = Vector2.RIGHT
	return base.rotated(deg_to_rad(giro_visao))


func _pegou_o_luka(luka: Node2D) -> void:
	_pegou = true
	falando = false
	_murmurio.visible = false
	_balao.text = "!"
	_balao.modulate = Color(1.0, 0.25, 0.2)
	_balao.visible = true
	_virar_para(luka.global_position - global_position)


func _atualizar_balao() -> void:
	_balao.visible = suspeita > 0.0
	# branco -> amarelo -> vermelho conforme a desconfiança sobe (igual ao vigia)
	_balao.modulate = Color.WHITE.lerp(Color(1.0, 0.85, 0.2), minf(suspeita * 2.0, 1.0)).lerp(
			Color(1.0, 0.25, 0.2), maxf(suspeita * 2.0 - 1.0, 0.0))


# --- Conversa e saída ----------------------------------------------------

func mostrar_murmurio(sim: bool) -> void:
	if _murmurio:
		_murmurio.visible = sim and not _pegou


## Fora da cena: invisível, sem colisão e sem visão (ainda não desceu, ou já subiu).
func ausente() -> void:
	visible = false
	visao_ligada = false
	_chegando = false
	falando = false
	if _balao:
		_balao.visible = false
	if _murmurio:
		_murmurio.visible = false
	($CollisionShape2D as CollisionShape2D).set_deferred("disabled", true)
	remove_from_group("obstaculos_navegacao")
	get_tree().call_group("navegacao", "refazer")


## Já está no lugar dele, trabalhando (o Luka foi pego depois que eles desceram).
func no_lugar() -> void:
	_chegando = false
	global_position = posicao_casa
	modulate.a = 1.0
	visible = true
	visao_ligada = true
	_pegou = false
	suspeita = 0.0
	facing = _facing_casa
	var cesto := get_node_or_null("Cesto") as Node2D
	if cesto:
		cesto.position = posicao_cesto
	($CollisionShape2D as CollisionShape2D).set_deferred("disabled", false)
	add_to_group("obstaculos_navegacao")
	get_tree().call_group("navegacao", "refazer")


## Aparece no primeiro ponto, desce pelo caminho com o cesto e vai até o lugar
## dele. Enxerga enquanto anda. Dá para usar com await.
func chegar(pontos: Array[Vector2], velocidade: float) -> void:
	_pegou = false
	suspeita = 0.0
	falando = false
	visao_ligada = true
	_chegando = true
	var forma := $CollisionShape2D as CollisionShape2D
	forma.set_deferred("disabled", true)  # andando, ele não empurra ninguém
	if not pontos.is_empty():
		global_position = pontos[0]
	modulate.a = 0.0
	visible = true
	var cesto := get_node_or_null("Cesto") as Node2D
	if cesto:
		cesto.position = Vector2(signf(posicao_cesto.x) * 10.0, 3.0)  # carregando
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)

	var caminho: Array[Vector2] = pontos.slice(1)
	caminho.append(posicao_casa)
	for ponto in caminho:
		if _pegou:
			return  # viu o Luka no caminho: a tela de capturado já pausou tudo
		var distancia := global_position.distance_to(ponto)
		if distancia < 1.0:
			continue
		_animar(ponto - global_position)
		var andar := create_tween()
		andar.tween_property(self, "global_position", ponto, distancia / velocidade)
		await andar.finished
	if _pegou:
		return

	_chegando = false
	facing = _facing_casa
	if cesto:
		create_tween().tween_property(cesto, "position", posicao_cesto, 0.3)
	forma.set_deferred("disabled", false)
	add_to_group("obstaculos_navegacao")
	get_tree().call_group("navegacao", "refazer")


## Pega o cesto, anda pelos pontos e some. Dá para usar com await.
func sair(pontos: Array[Vector2], velocidade: float) -> void:
	visao_ligada = false
	falando = false
	_balao.visible = false
	_murmurio.visible = false
	($CollisionShape2D as CollisionShape2D).set_deferred("disabled", true)
	# Saiu do caminho: a malha do vigia deixa de desviar dele
	remove_from_group("obstaculos_navegacao")
	get_tree().call_group("navegacao", "refazer")

	var cesto := get_node_or_null("Cesto") as Node2D
	if cesto:
		var pegar := create_tween()
		pegar.tween_property(cesto, "position", Vector2(signf(posicao_cesto.x) * 10.0, 3.0), 0.3)
		await pegar.finished

	for ponto in pontos:
		var distancia := global_position.distance_to(ponto)
		if distancia < 1.0:
			continue
		_animar(ponto - global_position)
		var andar := create_tween()
		andar.tween_property(self, "global_position", ponto, distancia / velocidade)
		await andar.finished

	var sumir := create_tween()
	sumir.tween_property(self, "modulate:a", 0.0, 0.4)
	await sumir.finished
	visible = false


# --- Animação ------------------------------------------------------------

func _montar_animacoes() -> void:
	var sprite := $AnimatedSprite2D as AnimatedSprite2D
	if folha == null:
		return
	var quadros := SpriteFrames.new()
	quadros.remove_animation("default")
	for direcao: String in LINHAS:
		var animacao := "walk_" + direcao
		quadros.add_animation(animacao)
		quadros.set_animation_speed(animacao, 8.0)
		quadros.set_animation_loop(animacao, true)
		for i in 3:
			var atlas := AtlasTexture.new()
			atlas.atlas = folha
			atlas.region = Rect2(i * 32, LINHAS[direcao] * 32, 32, 32)
			quadros.add_frame(animacao, atlas)
	sprite.sprite_frames = quadros
	_parar()


func _parar() -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return
	var sprite := get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite == null or sprite.sprite_frames == null:
		return
	if not sprite.sprite_frames.has_animation("walk_" + facing):
		return  # as animações ainda não foram montadas (_ready monta)
	sprite.animation = "walk_" + facing
	sprite.stop()
	sprite.frame = 0


## Vira para a direção dada e fica parado (o setter de facing já para a animação).
func _virar_para(direcao: Vector2) -> void:
	if absf(direcao.x) > absf(direcao.y):
		facing = "right" if direcao.x > 0 else "left"
	else:
		facing = "down" if direcao.y > 0 else "up"


func _animar(direcao: Vector2) -> void:
	_virar_para(direcao)
	($AnimatedSprite2D as AnimatedSprite2D).play("walk_" + facing)


func _criar_baloes() -> void:
	_balao = Label.new()
	_balao.text = "?"
	_balao.add_theme_font_size_override("font_size", 12)
	_balao.add_theme_color_override("font_outline_color", Color.BLACK)
	_balao.add_theme_constant_override("outline_size", 3)
	_balao.position = Vector2(-3, -30)
	_balao.material = SEM_SOMBRA  # não escurece com o porão
	_balao.visible = false
	add_child(_balao)

	_murmurio = Label.new()
	_murmurio.text = "..."
	_murmurio.add_theme_font_size_override("font_size", 10)
	_murmurio.add_theme_color_override("font_outline_color", Color.BLACK)
	_murmurio.add_theme_constant_override("outline_size", 3)
	_murmurio.position = Vector2(-6, -30)
	_murmurio.material = SEM_SOMBRA
	_murmurio.visible = false
	add_child(_murmurio)


# --- Só no editor --------------------------------------------------------

func _draw() -> void:
	if not Engine.is_editor_hint() or folha == null:
		return
	var linha: int = LINHAS.get(facing, 0)
	draw_texture_rect_region(folha, Rect2(-16, -16, 32, 32), Rect2(0, linha * 32, 32, 32))
	# Cone de visão (ajuda a montar a fase; no jogo ele é invisível)
	var olhar := _direcao_do_olhar()
	var meio := deg_to_rad(angulo_visao / 2.0)
	var cor := Color(1.0, 0.85, 0.3, 0.6)
	draw_line(Vector2.ZERO, olhar.rotated(-meio) * alcance, cor, 1.0)
	draw_line(Vector2.ZERO, olhar.rotated(meio) * alcance, cor, 1.0)
	draw_arc(Vector2.ZERO, alcance, olhar.angle() - meio, olhar.angle() + meio, 24, cor, 1.0)
