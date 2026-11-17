extends Area2D
## Carta escondida no porão. O Luka lê com "interagir" (E) e guarda no bolso.
## O texto pode ser editado no Inspetor.

signal lida

const TELA_CARTA := preload("res://scenes/ui/tela_carta.tscn")

@export var titulo := "Carta Imperial"
@export_multiline var texto := "Dom Pedro II, Imperador Constitucional e Defensor Perpétuo do Brasil, faz saber que houve por bem nomear o Coronel Frederico Carneiro de Campos para o cargo de Presidente da Província de Mato Grosso, devendo seguir viagem a Cuiabá e tomar posse do governo."
## Local e data, no canto de baixo da carta.
@export var data := "Rio de Janeiro, 1864."
## Comentário do Luka que aparece embaixo da carta. Deixe vazio para não mostrar.
@export_multiline var pensamento := "Carneiro de Campos... eu li esse nome no livro, antes de cair aqui. Ele nunca chegou a Cuiabá."

@onready var dica: Label = $Dica


func _ready() -> void:
	dica.visible = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(corpo: Node2D) -> void:
	if corpo.is_in_group("jogador"):
		corpo.carta_perto = self
		dica.visible = true


func _on_body_exited(corpo: Node2D) -> void:
	if corpo.is_in_group("jogador"):
		if corpo.carta_perto == self:
			corpo.carta_perto = null
		dica.visible = false


func ler(leitor: Node2D) -> void:
	leitor.carta_perto = null
	dica.visible = false
	var tela := TELA_CARTA.instantiate()
	tela.titulo = titulo
	tela.texto = texto
	tela.data = data
	tela.pensamento = pensamento
	tela.fechada.connect(_guardar)
	get_tree().current_scene.add_child(tela)


func _guardar() -> void:
	lida.emit()
	queue_free()  # o Luka guardou a carta no bolso
