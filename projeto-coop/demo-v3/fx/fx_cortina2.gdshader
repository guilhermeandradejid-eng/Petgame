// v3 r1: CORTINA D'ÁGUA da goteira (substitui os bastões brancos paralelos). Uma fita curva por camada (2-3
// camadas, cada uma rolando a UV numa velocidade): faixas verticais de ruído com bordas DESFIADAS, erosão de alfa
// que parte a água em fios embaixo e uma névoa macia na base. Iluminada pelas luzes de efeito e pelas poças quentes.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
#include "res://shaders/comum.gdshaderinc"
uniform float tempo = 0.0;
uniform float vel = 1.0;
uniform float semente = 0.0;
uniform float alfa = 0.6;
uniform float alt = 9.0;
uniform float larg = 2.0;
uniform vec3 cor : source_color = vec3(0.42, 0.55, 0.64);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float x = UV.x;              // através
	float y = UV.y;              // 0 no topo, 1 no chão
	float fy = y * alt;          // metros
	float sx = x * larg;
	float s1 = vnoise(vec2(sx * 9.0 + semente * 7.0, fy * 0.35 - tempo * vel * 3.2));
	float s2 = vnoise(vec2(sx * 23.0 - semente * 3.0, fy * 0.9 - tempo * vel * 4.6));
	float s3 = vnoise(vec2(sx * 4.0 + semente, fy * 0.12 - tempo * vel * 1.4));
	float st = s1 * 0.5 + s2 * 0.3 + s3 * 0.2;
	// bordas desfiadas (a largura útil oscila descendo)
	float ed = min(x, 1.0 - x);
	float fray = 0.1 + 0.08 * vnoise(vec2(fy * 1.6 - tempo * vel * 3.0, semente * 3.0 + step(0.5, x)));
	float edge = smoothstep(fray * 0.35, fray, ed);
	// erosão: embaixo a lâmina se parte em fios; em cima nasce do rasgo
	float ero = smoothstep(0.5, 0.97, y);
	float a = smoothstep(0.34 + ero * 0.3, 0.52 + ero * 0.28, st) * edge * smoothstep(0.0, 0.06, y);
	// 2 tons + veio claro fino + beirada escura do próprio tom
	vec3 c = mix(cor * 0.62, cor * 1.08, smoothstep(0.5, 0.72, st));
	c = mix(c, mix(cor, vec3(0.9, 0.96, 1.0), 0.45), smoothstep(0.78, 0.84, s2) * 0.8);
	c = mix(c * 0.55, c, smoothstep(0.0, 0.08, a));
	vec3 nrm = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 L = luz_fx(wp, nrm);
	c += c * L * 1.2 + L * 0.05;
	float sp = poca_k(lq0, wp) + poca_k(lq1, wp) + poca_k(lq2, wp) + poca_k(lq3, wp) + poca_k(lq4, wp)
		+ poca_k(lq5, wp) + poca_k(lq6, wp) + poca_k(lq7, wp) + poca_k(lq8, wp) + poca_k(lq9, wp);
	c += c * vec3(1.0, 0.64, 0.3) * min(sp, 1.2) * 0.8;
	// névoa macia na base (borrifo)
	float nev = smoothstep(0.82, 1.0, y) * (0.45 + 0.55 * vnoise(vec2(sx * 2.0 + tempo * 0.4, fy * 0.8 - tempo * 0.6))) * (0.4 + 0.6 * edge);
	float A = max(a * alfa, nev * 0.32);
	c = mix(c, cor * 0.95 + L * 0.1, nev * (1.0 - a));
	if (A < 0.01) discard;
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(c, f.rgb, f.a));
	ALPHA = A;
}
