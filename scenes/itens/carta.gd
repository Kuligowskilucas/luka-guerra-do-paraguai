extends Area2D
## Carta escondida no porão. O Luka lê com "interagir" (E) e guarda no bolso.
## O texto pode ser editado no Inspetor.

signal lida

const TELA_CARTA := preload("res://scenes/ui/tela_carta.tscn")

@export var titulo := "Frederico Carneiro de Campos"
@export_multiline var texto := "Eu o Imperador Constitucional, e Defensor Perpetuo do Brazil vos Envio muito saudar. Tendo attenção ao vosso distincto merecimento, e patriotismo: Hei por bem Nomear-vos Presidente da Provincia de Matto-Grosso."
## Local e data, no canto de baixo da carta.
@export var data := "Rio de Janeiro, 11 de Março de 1864"
## Comentário do Luka que aparece embaixo da carta. Deixe vazio para não mostrar.
@export_multiline var pensamento := "Pera... esse cara tava no livro. O navio dele foi capturado no caminho. Eu tô nesse navio?"
## Trecho do livro que esta carta faz voltar (o "Id" do trecho no capítulo).
## Vazio = a carta não aparece no livro.
@export var id_livro := "carta"

@onready var dica: Label = $Dica


func _ready() -> void:
	# Já lida antes de o Luka ser pego: está no bolso dele (e no livro), não no chão
	if id_livro != "" and Livro.foi_descoberto(id_livro):
		queue_free()
		return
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
	# O livro guarda uma cópia da carta para o Luka reler depois
	Livro.registrar(id_livro, {
		"tipo": "carta",
		"titulo": titulo,
		"texto": texto,
		"data": data,
		"pensamento": pensamento,
	})
	lida.emit()
	queue_free()  # o Luka guardou a carta no bolso
