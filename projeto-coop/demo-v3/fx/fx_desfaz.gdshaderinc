// v3, efeitos: morte de inimigo, desfazer em tinta e fuligem (material_override por superfície, só durante a morte).
// Quadros: clarão branco; a tinta toma o corpo com rachas magenta (a vida que escapa); o corpo se desfaz de cima
// para baixo com a beirada em brasa magenta.
#include "res://shaders/comum.gdshaderinc"
uniform float prog = 0.0;          // 0..0.25 rachas tomam o corpo; 0.25..1 desfaz
uniform float clarao_k = 0.0;      // 1 = branco
uniform float base_y = 0.0;
uniform float altura = 1.0;
uniform vec3 brasa : source_color = vec3(0.94, 0.24, 0.62);
varying vec3 wn;
varying vec3 wp;
void vertex() { wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 n = normalize(wn);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	float h = clamp((wp.y - base_y) / altura, 0.0, 1.0);
	float nz = vnoise3(wp * 9.0) * 0.6 + vnoise3(wp * 23.0) * 0.4;
	float v = nz * 0.45 + (1.0 - h) * 0.55;
	float lim = (prog - 0.25) / 0.75 * 1.05;
	if (v < lim) discard;
	float fr = 1.0 - clamp(dot(n, V), 0.0, 1.0);
	vec3 c = vec3(0.025, 0.02, 0.035) + vec3(0.05, 0.06, 0.09) * step(0.6, fr);
	// rachas magenta se espalhando (rede de veios)
	float veia = step(abs(vnoise3(wp * 13.0) - 0.5), 0.05 * clamp(prog * 6.0, 0.0, 1.0)) * step(0.02, prog);
	c = mix(c, brasa * 1.3, veia * (1.0 - smoothstep(0.6, 1.0, prog)));
	float beira = step(v, lim + 0.07);
	float beira2 = step(v, lim + 0.03);
	c = mix(c, brasa * 1.2, beira * step(0.25, prog));
	c = mix(c, vec3(1.0, 0.75, 0.9) * 1.3, beira2 * step(0.25, prog));
	c = mix(c, vec3(1.0), clarao_k);
	vec4 fg = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(c, fg.rgb, fg.a));
}
