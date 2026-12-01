extends Control
## Ficha do teste com jogadores: nome (ou apelido) e idade antes de começar.
## Para usar: botão direito neste arquivo (ficha_teste.tscn) → Definir como Cena
## Principal, e rodar com F5. Cada partida é gravada pelo RegistroTeste em
## user://testes/ (no editor: Projeto → Abrir Pasta de Dados do Usuário).
## Durante o teste: F9 anota que o professor ajudou; F10 encerra e volta para cá.

const REGISTRO := preload("res://scenes/teste/registro_teste.gd")
const FASE := "res://scenes/porao/porao.tscn"

@onready var campo_nome: LineEdit = %Nome
@onready var campo_idade: LineEdit = %Idade
@onready var botao: Button = %Comecar


func _ready() -> void:
	get_tree().paused = false
	_garantir_registro()
	campo_nome.text_changed.connect(func(_texto: String) -> void: _atualizar_botao())
	campo_idade.text_changed.connect(_so_numeros)
	campo_nome.text_submitted.connect(func(_texto: String) -> void: campo_idade.grab_focus())
	campo_idade.text_submitted.connect(func(_texto: String) -> void: _comecar())
	botao.pressed.connect(_comecar)
	_atualizar_botao()
	campo_nome.grab_focus()


## O registro mora na raiz: continua vivo quando a fase recarrega ou troca de cena.
func _garantir_registro() -> void:
	var raiz := get_tree().root
	if raiz.has_node("RegistroTeste"):
		return
	var registro := REGISTRO.new()
	registro.name = "RegistroTeste"
	raiz.add_child.call_deferred(registro)


func _so_numeros(texto: String) -> void:
	var limpo := ""
	for letra in texto:
		if letra >= "0" and letra <= "9":
			limpo += letra
	if limpo != texto:
		campo_idade.text = limpo
		campo_idade.caret_column = limpo.length()
	_atualizar_botao()


func _atualizar_botao() -> void:
	botao.disabled = campo_nome.text.strip_edges() == "" or campo_idade.text.to_int() <= 0


func _comecar() -> void:
	if botao.disabled:
		return
	var registro := get_tree().root.get_node_or_null("RegistroTeste")
	if registro == null:
		return  # ainda entrando na raiz (só acontece no primeiro instante)
	registro.comecar(campo_nome.text.strip_edges(), campo_idade.text.to_int())
	Livro.zerar()
	get_tree().change_scene_to_file(FASE)
