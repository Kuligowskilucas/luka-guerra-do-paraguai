extends CanvasLayer
## Tela preta que atravessa a troca de cena (do quarto para o porão).
## Fica na raiz da árvore, fora da cena, então não some quando a cena troca.
## Começa preta e clareia devagar, enquanto o Luka já está despencando no porão.

## Tempo preto antes de começar a clarear, em segundos.
@export var espera := 0.15
## Tempo para clarear, em segundos.
@export var duracao := 0.9

var _preto: ColorRect


func _init() -> void:
	add_to_group("passagem")  # o menu de pausa não abre durante a passagem
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_preto = ColorRect.new()
	_preto.color = Color.BLACK
	_preto.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_preto)


## Troca para a cena dada e clareia depois.
func atravessar(arvore: SceneTree, cena: String) -> void:
	arvore.root.add_child(self)
	arvore.change_scene_to_file(cena)
	await arvore.process_frame
	await arvore.process_frame
	var tween := create_tween()
	tween.tween_interval(espera)
	tween.tween_property(_preto, "color:a", 0.0, duracao)
	tween.tween_callback(queue_free)
