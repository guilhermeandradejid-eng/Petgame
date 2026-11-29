// v3, efeitos [só PC]: distorção do ar. Cartão virado para a câmera que desloca a imagem da tela: 0 anel de choque
// (empurra para fora numa coroa que cresce), 1 calor (ondula para cima, sobre chamas e brasas).
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, blend_mix;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap;
uniform int desenho = 0;
uniform float prog = 0.0;
uniform float forca = 0.02;
uniform float tempo = 0.0;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 v = c + INV_VIEW_MATRIX[0].xyz * VERTEX.x * s + INV_VIEW_MATRIX[1].xyz * VERTEX.y * s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v, 1.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	vec2 off = vec2(0.0);
	if (desenho == 0) {
		float k = 1.0 - smoothstep(0.0, 0.16, abs(d - prog * 0.9));
		off = (p / max(d, 1e-3)) * k * forca * (1.0 - prog);
	} else {
		float m = smoothstep(1.0, 0.3, d);
		off = vec2(sin(p.y * 14.0 - tempo * 9.0), sin(p.x * 9.0 + tempo * 6.0) * 0.5) * forca * m;
	}
	off.y = -off.y;
	// r2b: só onde o ar está deslocado (o resto do cartão é transparente: nada de "janela" visível na tela)
	float m = smoothstep(0.0008, 0.004, length(off)) * (1.0 - smoothstep(0.85, 1.0, d));
	if (m < 0.01) discard;
	ALBEDO = texture(tela, SCREEN_UV + off).rgb;
	ALPHA = m;
}
