shader_type canvas_item;
// Riscos de luz andando no rio da tela inicial, presos à grade de pixels do jogo.

// Tamanho do retângulo em pixels do jogo (320x180), para os riscos ficarem pixelados.
uniform vec2 tamanho = vec2(320.0, 68.0);
uniform vec4 cor : source_color = vec4(0.27, 0.36, 0.55, 0.6);
// Pixels por segundo da correnteza.
uniform float velocidade = 6.0;

float sorteio(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void fragment() {
	vec2 p = floor(UV * tamanho);
	float prof = p.y / tamanho.y;  // 0 = perto da margem
	float h = sorteio(p.y + 3.0);
	// cada linha anda numa velocidade e tem riscos de um tamanho
	float x = p.x + floor(TIME * velocidade * (0.6 + h * 0.8));
	float passo = 18.0 + h * 26.0;
	float seg = floor(x / passo);
	float pos = fract(x / passo);
	float aceso = step(0.78, sorteio(seg * 7.13 + p.y * 1.7));
	aceso *= step(pos, 0.12 + 0.2 * prof);
	aceso *= step(0.5, fract(p.y * 0.5));  // linha sim, linha não
	COLOR = vec4(cor.rgb, cor.a * aceso * (1.0 - prof * 0.4));
}
