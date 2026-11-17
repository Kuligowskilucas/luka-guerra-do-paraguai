extends Area2D
## Pedaço de carvão. O Luka pega com "interagir" (E) e joga para onde está olhando.
## Quando cai, faz barulho: os guardas por perto vão até lá investigar.

## Tempo que o carvão fica no ar, em segundos.
@export var duracao_voo := 0.35
## Altura do arco do arremesso, em pixels.
@export var altura_arco := 10.0

const SOM_CAIU := preload("res://assets/sons/carvao_cai.wav")

@onready var sprite: Sprite2D = $Sprite2D
@onready var dica: Label = $Dica

var voando := false
var som: AudioStreamPlayer2D


func _ready() -> void:
	dica.visible = false
	som = AudioStreamPlayer2D.new()
	som.stream = SOM_CAIU
	add_child(som)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(corpo: Node2D) -> void:
	if corpo.is_in_group("jogador") and not voando:
		corpo.carvao_perto = self
		dica.visible = true


func _on_body_exited(corpo: Node2D) -> void:
	if corpo.is_in_group("jogador"):
		if corpo.carvao_perto == self:
			corpo.carvao_perto = null
		dica.visible = false


func pegar() -> void:
	visible = false
	dica.visible = false
	set_deferred("monitoring", false)


func jogar(origem: Vector2, destino: Vector2) -> void:
	global_position = origem
	visible = true
	voando = true
	var tween := create_tween()
	tween.tween_method(_voar.bind(origem, destino), 0.0, 1.0, duracao_voo)
	tween.tween_callback(_caiu)


func _voar(t: float, origem: Vector2, destino: Vector2) -> void:
	global_position = origem.lerp(destino, t)
	sprite.position.y = -altura_arco * 4.0 * t * (1.0 - t)  # arco


func _caiu() -> void:
	voando = false
	sprite.position.y = 0.0
	set_deferred("monitoring", true)
	som.pitch_scale = randf_range(0.9, 1.1)  # cada queda soa um pouco diferente
	som.play()
	get_tree().call_group("guardas", "ouvir_barulho", global_position)
