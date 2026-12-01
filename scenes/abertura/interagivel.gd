extends Area2D
## Coisa do quarto que o Luka usa com "interagir" (E): mochila, celular, mesa.
## Aparece o "E" em cima quando ele chega perto, como na carta do porão.
## Usa o mesmo gancho da carta no luka.gd (carta_perto + ler()), então o Luka não
## precisou mudar. O que acontece depois fica com a cena (sinal "usado").

signal usado

## Desligado = não mostra o "E" nem responde (ex.: a mesa antes de ter o livro).
@export var ativo := true:
	set(valor):
		ativo = valor
		if is_node_ready():
			_atualizar()

@onready var dica: Label = $Dica

var _jogador: Node2D = null


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_atualizar()


func _on_body_entered(corpo: Node2D) -> void:
	if corpo.is_in_group("jogador"):
		_jogador = corpo
		_atualizar()


func _on_body_exited(corpo: Node2D) -> void:
	if corpo == _jogador:
		if _jogador.carta_perto == self:
			_jogador.carta_perto = null
		_jogador = null
		_atualizar()


# Se o Luka está perto de duas coisas e usa uma, a outra volta a valer para o E.
func _process(_delta: float) -> void:
	if ativo and _jogador != null and _jogador.carta_perto == null:
		_jogador.carta_perto = self


func _atualizar() -> void:
	var perto := ativo and _jogador != null
	dica.visible = perto
	if _jogador == null:
		return
	if perto:
		_jogador.carta_perto = self
	elif _jogador.carta_perto == self:
		_jogador.carta_perto = null


## Chamado pelo Luka quando aperta E perto daqui.
func ler(leitor: Node2D) -> void:
	if not ativo:
		return
	if leitor.carta_perto == self:
		leitor.carta_perto = null
	dica.visible = false
	usado.emit()
