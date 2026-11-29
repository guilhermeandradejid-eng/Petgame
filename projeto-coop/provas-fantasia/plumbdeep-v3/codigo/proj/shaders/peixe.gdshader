// Rodada 2 (cenário): PEIXES-DE-POÇA. Cartões deitados logo abaixo da água: cada um nada num laço dentro da poça
// (vértice, tempo global), com o corpo ondulando; o desenho é uma silhueta clara e fosca de peixe cego e um
// brilho curto quando ele vira (a escama pega a luz). Aditivo e fraco: lê como vida, não como alvo.
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, cull_disabled, depth_draw_never, fog_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform vec3 cor = vec3(0.35, 0.55, 0.6);
uniform float forca = 0.5;
uniform vec2 raio = vec2(3.2, 2.0);
varying vec3 wp;
varying float vira;
varying float ond;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float rnd = fract(sin(float(INSTANCE_ID) * 12.9898 + o.x) * 43758.5453);
	float w = (0.18 + 0.15 * rnd) * (rnd > 0.5 ? 1.0 : -1.0);
	float t = vento.w * w + rnd * 6.283;
	vec2 c = vec2(cos(t) * raio.x * (0.45 + 0.5 * rnd), sin(t * (1.0 + 0.3 * rnd)) * raio.y * (0.4 + 0.5 * rnd));
	vec2 c2 = vec2(cos(t + 0.02) * raio.x * (0.45 + 0.5 * rnd), sin((t + 0.02) * (1.0 + 0.3 * rnd)) * raio.y * (0.4 + 0.5 * rnd));
	vec2 fw = normalize(c2 - c + 1e-5);
	vec2 lat = vec2(-fw.y, fw.x);
	ond = sin(vento.w * 9.0 + rnd * 20.0);
	vira = pow(abs(sin(t * 2.0)), 12.0);
	float s = length(MODEL_MATRIX[0].xyz);
	// cartão: x ao longo do corpo, y de lado
	vec2 q = VERTEX.xy * s;
	q.y += ond * 0.03 * (q.x * q.x) / max(s * s * 0.25, 1e-3) * s;
	vec2 p2 = o.xz + c + fw * q.x + lat * q.y;
	wp = vec3(p2.x, o.y, p2.y);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
}
void fragment() {
	vec2 u = UV * 2.0 - 1.0;       // x: cauda (-1) .. cabeça (+1)
	float corpo = smoothstep(1.0, 0.85, length(vec2(u.x * 1.0, u.y * 3.2 / (0.6 + 0.4 * (1.0 - abs(u.x))))));
	float cauda = smoothstep(0.08, 0.0, abs(u.y) - (-u.x - 0.6) * 0.8) * step(u.x, -0.6) * step(-1.0, u.x);
	float m = max(corpo, cauda);
	vec3 c = cor * m * (0.5 + 0.5 * smoothstep(-1.0, 0.6, u.x));
	c += vec3(0.8, 0.95, 1.0) * vira * corpo * smoothstep(0.4, 0.0, abs(u.y)) * 1.2;
	ALBEDO = saida(c * forca);
}
