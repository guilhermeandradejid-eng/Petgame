// v3, efeitos: chama desenhada (vela, lanterna, tocha). Cartão que gira só no eixo vertical; silhueta em gota com
// línguas que sobem; 3 faixas chapadas (miolo creme, corpo laranja, beirada vermelha escura); a silhueta dança.
// 'aviva' (0..1) é a labareda do pico; 'inclina' é o vento; 'apaga' encolhe a chama até o pavio.
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform float tempo = 0.0;
uniform float aviva = 0.0;
uniform float inclina = 0.0;
uniform float apaga = 0.0;
uniform float semente = 0.0;
uniform vec3 miolo : source_color = vec3(1.0, 0.94, 0.7);
uniform vec3 corpo : source_color = vec3(1.0, 0.55, 0.14);
uniform vec3 beira : source_color = vec3(0.6, 0.12, 0.04);
varying vec3 wp;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 to = CAMERA_POSITION_WORLD - c; to.y = 0.0;
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), normalize(to)));
	vec3 v = c + r * VERTEX.x * s + vec3(0.0, (VERTEX.y + 0.5) * s, 0.0);
	wp = c;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v, 1.0);
}
float hs(float x) { return fract(sin(x * 91.3458) * 47453.5453); }
void fragment() {
	// quad de 1 x 2 (largura x altura) com a base em y = 0
	vec2 p = vec2(UV.x * 2.0 - 1.0, (1.0 - UV.y));
	float t = tempo + semente * 10.0;
	float alt = (0.62 + 0.3 * aviva + 0.05 * sin(t * 13.0) + 0.04 * sin(t * 21.0 + 1.0)) * (1.0 - apaga * 0.8);
	float y = p.y / max(alt, 0.05);
	float danca = sin(t * 7.0 - y * 4.0) * 0.08 + sin(t * 12.0 - y * 7.0) * 0.04;
	float x = p.x - (danca + inclina * 0.5) * y * y;
	float larg = 0.5 * sqrt(clamp(y * 3.0, 0.0, 1.0)) * pow(clamp(1.0 - y, 0.0, 1.0), 0.75) * (1.0 + 0.25 * aviva);
	float n = vnoise(vec2(x * 3.0, y * 2.6 - t * 3.2)) ;
	float bnd = larg * (0.75 + 0.5 * n);
	float v = 1.0 - abs(x) / max(bnd, 1e-3);
	float lingua = step(0.55, y) * step(n, 0.32 + (y - 0.55) * 0.9);
	float a = step(0.0, v) * step(y, 1.0) * (1.0 - lingua);
	float vb = v * (1.0 - y * 0.55) + (n - 0.5) * 0.22;
	vec3 c = beira;
	c = mix(c, corpo, step(0.2, vb));
	c = mix(c, miolo, step(0.5 - aviva * 0.12, vb));
	// pé azulado da chama (combustão), só embaixo
	c = mix(c, vec3(0.35, 0.45, 0.9), step(y, 0.12) * step(0.25, vb) * (1.0 - aviva));
	if (a < 0.5) discard;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	float e = 1.0;
#else
	float e = 1.6 + aviva * 1.2;
#endif
	ALBEDO = saida(c * mix(1.0, e, step(0.5, vb)));
}
