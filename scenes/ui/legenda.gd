extends CanvasLayer
## Caixa embaixo da tela para as falas que o Luka ouve e para os pensamentos dele.
## Não pausa o jogo. Usada pela conversa (scenes/conversa/conversa.gd).

## Tempo para a caixa aparecer e sumir, em segundos.
@export var duracao_fade := 0.15

@onready var caixa: PanelContainer = $Caixa
@onready var texto: RichTextLabel = $Caixa/Texto

var _atual := ""
var _escondendo := false
var _tween: Tween


## Mostra "Nome: fala", com o nome na cor dada. Pode chamar todo quadro.
func mostrar(nome: String, cor: Color, fala: String) -> void:
	_trocar("[color=#%s]%s:[/color] %s" % [cor.to_html(false), nome, fala])


## Mostra um aviso sem nome, em cinza (ex.: vozes abafadas ao longe).
func mostrar_aviso(aviso: String) -> void:
	_trocar("[color=#9a94a8]%s[/color]" % aviso)


func _trocar(novo: String) -> void:
	if novo != _atual:
		_atual = novo
		texto.text = novo
	if not caixa.visible or _escondendo:
		_escondendo = false
		caixa.visible = true
		_animar(1.0)


func esconder() -> void:
	if caixa.visible and not _escondendo:
		_escondendo = true
		_atual = ""
		_animar(0.0)


func _ready() -> void:
	caixa.visible = false
	caixa.modulate.a = 0.0


# Com o jogo pausado (carta aberta, capturado, fase concluída) a legenda some.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		visible = false
	elif what == NOTIFICATION_UNPAUSED:
		visible = true


func _animar(alvo: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(caixa, "modulate:a", alvo, duracao_fade)
	if alvo == 0.0:
		_tween.tween_callback(_sumiu)


func _sumiu() -> void:
	caixa.visible = false
	_escondendo = false
