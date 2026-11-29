// Janela acesa do povoado distante (r1): não é mais um quadrado laranja solto. Cada instância desenha a SILHUETA de
// uma casa encaixada na parede (fachada escura, telhado em ponta ou varanda com parapeito) e, nela, 1 ou 2 janelas
// de tamanhos e brilhos diferentes, com moldura escura e caixilho em cruz; a luz tremula devagar com fase própria e
// o vidro passa de 1 no PC (o glow faz o halo suave).
shader_type spatial;
render_mode unshaded, blend_mix, shadows_disabled, cull_disabled, depth_draw_never, fog_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform float forca = 1.0;
uniform vec3 cor : source_color = vec3(1.0, 0.62, 0.26);
uniform vec3 fachada : source_color = vec3(0.045, 0.05, 0.065);
varying vec3 wp;
varying float rnd;
varying float rnd2;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	wp = c;
	rnd = fract(sin(dot(c.xz, vec2(12.9898, 78.233))) * 43758.5);
	rnd2 = fract(sin(dot(c.xy, vec2(39.346, 11.135))) * 24634.6);
	float s = length(MODEL_MATRIX[0].xyz) * (1.25 + 0.5 * rnd2);
	vec3 v = c + INV_VIEW_MATRIX[0].xyz * VERTEX.x * s * (1.0 + 0.6 * rnd) + vec3(0.0, 1.0, 0.0) * VERTEX.y * s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v, 1.0);
}
float jan(vec2 q, vec2 c, vec2 h) {
	vec2 d = abs(q - c) - h;
	return max(d.x, d.y);
}
void fragment() {
	vec2 q = vec2(UV.x, 1.0 - UV.y);    // 0..1, y para cima
	// casa: corpo retangular + telhado (ponta) ou varanda (parapeito com colunas)
	float corpo = step(abs(q.x - 0.5), 0.42) * step(q.y, 0.7);
	float tel = step(rnd2, 0.6) * step(q.y, 0.7 + (0.42 - abs(q.x - 0.5)) * 0.65) * step(0.7, q.y);
	float var = step(0.6, rnd2) * step(abs(q.x - 0.5), 0.47) * step(abs(q.y - 0.17), 0.03);
	float col = step(0.6, rnd2) * step(q.y, 0.17) * step(abs(fract(q.x * 5.0) - 0.5), 0.12) * step(abs(q.x - 0.5), 0.47);
	float casa = clamp(corpo + tel + var + col, 0.0, 1.0);
	// 1 ou 2 janelas
	float dois = step(0.45, rnd);
	vec2 c1 = vec2(dois > 0.5 ? 0.3 : 0.5, 0.42);
	vec2 c2 = vec2(0.7, 0.45);
	vec2 h1 = vec2(0.11, 0.15) * (0.8 + 0.4 * rnd2);
	vec2 h2 = vec2(0.09, 0.12);
	float d1 = jan(q, c1, h1);
	float d2 = dois > 0.5 ? jan(q, c2, h2) : 1.0;
	float vid = step(min(d1, d2), 0.0);
	float mold = step(min(d1, d2), 0.025) * (1.0 - vid);
	float cx = step(abs(q.x - c1.x), 0.012) + step(abs(q.y - c1.y - 0.02), 0.012);
	float t = vento.w;
	float trem = 0.8 + 0.12 * sin(t * (0.7 + rnd) + rnd * 20.0) + 0.08 * sin(t * (2.3 + rnd2) + rnd2 * 9.0);
	float apaga = step(0.12, fract(rnd * 7.3 + rnd2));      // algumas janelas apagadas
	vec3 luz = cor * forca * (0.45 + 0.75 * rnd2) * trem * apaga;
	vec3 c = fachada * (0.8 + 0.4 * rnd);
	c = mix(c, fachada * 0.5, mold);
	c = mix(c, luz * (1.0 - 0.7 * clamp(cx, 0.0, 1.0) * step(d1, 0.0)), vid);
	float a = max(casa * 0.92, vid);
	if (a < 0.02) discard;
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(c, f.rgb, f.a * (1.0 - vid * 0.5)));
	ALPHA = a * (1.0 - f.a * 0.6);
}
