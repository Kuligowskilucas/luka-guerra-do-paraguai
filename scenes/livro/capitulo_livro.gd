class_name CapituloLivro
extends Resource
## Um capítulo do livro de história do Luka: título e parágrafos, em ordem.
## Os parágrafos enchem a página da esquerda e o resto vai para a da direita.

## Linha pequena em cima do título (ex.: "Capítulo 1 · O estopim").
@export var subtitulo := ""
@export var titulo := ""
@export var trechos: Array[TrechoLivro] = []
