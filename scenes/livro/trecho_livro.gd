class_name TrechoLivro
extends Resource
## Um parágrafo do capítulo no livro de história do Luka.
## Os textos são editados no Inspetor, abrindo o arquivo do capítulo (.tres).

## Nome que revela este trecho. Tem que ser igual ao "Id Livro" da carta ou da
## conversa que o Luka precisa descobrir.
@export var id := ""
## Data ou título curto em cima do parágrafo.
@export var cabecalho := ""
## Texto do livro, no tom de livro didático. Fica apagado até o Luka descobrir.
@export_multiline var texto := ""
## Bilhete do Luka a caneta azul, embaixo do parágrafo. Vazio = sem bilhete.
@export var nota_luka := ""
## Ainda não aconteceu: o cabeçalho aparece, mas o texto fica borrado o tempo todo.
@export var borrado := false

@export_group("Fonte")
## Nome da fonte na página da direita (ex.: "Carta imperial"). Vazio = sem fonte.
@export var fonte_nome := ""
## Linha pequena embaixo do nome da fonte.
@export var fonte_detalhe := ""
## Como aparece na tela de capturado: "O livro guardou: a carta."
@export var nome_curto := ""
