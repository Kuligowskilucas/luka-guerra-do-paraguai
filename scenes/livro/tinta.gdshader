shader_type canvas_item;
// Faz um texto aparecer como tinta se espalhando no papel: da esquerda para a
// direita e de cima para baixo, com a borda irregular. A tela do livro anima
// "progresso" de 0 até 1.

uniform float progresso : hint_range(0.0, 1.0) = 1.0;
// Tamanho do texto em pixels (a tela do livro preenche).
uniform vec2 tamanho = vec2(128.0, 40.0);

varying vec2 posicao;

float acaso(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(acaso(i), acaso(i + vec2(1.0, 0.0)), f.x),
			mix(acaso(i + vec2(0.0, 1.0)), acaso(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	posicao = VERTEX;
}

void fragment() {
	vec2 rel = clamp(posicao / max(tamanho, vec2(1.0)), 0.0, 1.0);
	float leitura = rel.y * 0.5 + rel.x * 0.5;
	float limiar = leitura * 0.75 + ruido(posicao * 0.3) * 0.25;
	COLOR.a *= smoothstep(limiar - 0.06, limiar + 0.02, progresso * 1.08);
}
