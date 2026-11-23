extends Node
## O livro de história do Luka. É um autoload: fica vivo o jogo inteiro, fora da
## cena da fase. Por isso o que o Luka descobriu não se perde quando ele é pego e
## a fase recomeça. Só o "Jogar de novo" apaga tudo (zerar).
## A ação "livro" (Tab) abre o livro durante o jogo.

signal registrado(id: String)

const TELA_LIVRO := preload("res://scenes/livro/tela_livro.tscn")
const AVISO := preload("res://scenes/livro/aviso_livro.tscn")

## O capítulo mostrado no livro. Os textos ficam no arquivo .tres (editar no Inspetor).
var capitulo: CapituloLivro = preload("res://scenes/livro/capitulo_1_estopim.tres")
## id -> conteúdo da fonte para reler (o que a carta ou a conversa mandou).
var descobertos := {}
## ids que o jogador já viu aparecer no livro: a tinta só se espalha uma vez.
var vistos := {}
## O que a fase já fez e tem que continuar feito depois que o Luka é pego
## (a queda já aconteceu, em que fala a conversa parou...). Zera junto com o livro.
var memoria := {}

var _aviso: Node


func _ready() -> void:
	_aviso = AVISO.instantiate()
	add_child(_aviso)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("livro") and pode_abrir():
		get_viewport().set_input_as_handled()
		abrir()


## Guarda uma descoberta e mostra o aviso. Devolve false se já estava no livro.
func registrar(id: String, fonte := {}) -> bool:
	if id == "" or descobertos.has(id):
		return false
	descobertos[id] = fonte
	registrado.emit(id)
	_aviso.mostrar()
	return true


func foi_descoberto(id: String) -> bool:
	return descobertos.has(id)


## Guarda um pedaço do estado da fase (ver "memoria").
func lembrar(chave: String, valor: Variant) -> void:
	memoria[chave] = valor


func lembrado(chave: String, padrao: Variant = null) -> Variant:
	return memoria.get(chave, padrao)


## Só abre durante o jogo: com o Luka na cena e nenhuma outra tela aberta.
func pode_abrir() -> bool:
	var arvore := get_tree()
	return not arvore.paused and arvore.current_scene != null \
			and arvore.get_first_node_in_group("jogador") != null


func abrir() -> void:
	_aviso.esconder()
	get_tree().current_scene.add_child(TELA_LIVRO.instantiate())


## Para a tela de capturado: "a carta", "a carta e a conversa"... Vazio se nada.
func resumo_guardado() -> String:
	var nomes := PackedStringArray()
	for trecho in capitulo.trechos:
		if descobertos.has(trecho.id) and trecho.nome_curto != "":
			nomes.append(trecho.nome_curto)
	if nomes.size() <= 1:
		return "".join(nomes)
	return ", ".join(nomes.slice(0, nomes.size() - 1)) + " e " + nomes[nomes.size() - 1]


## Apaga tudo o que o livro guardou (Jogar de novo).
func zerar() -> void:
	descobertos.clear()
	vistos.clear()
	memoria.clear()
	_aviso.esconder()
