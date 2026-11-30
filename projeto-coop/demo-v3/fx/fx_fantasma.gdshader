// v4, efeitos: FANTASMA do herói (cópia congelada da pose, como material_override de uma cópia da malha com
// esqueleto próprio). Aditivo: borda por fresnel em 2 degraus na cor da habilidade, véu interno fraco, faixas
// horizontais finas que correm (imagem residual) e o corpo se apaga por EROSÃO que varre ao longo de um eixo (de trás
// para a frente na Investida, de baixo para cima no Lampejo). 'quebra' estilhaça em células com beirada clara.
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back, depth_draw_never, blend_add;
#include "res://shaders/comum.gdshaderinc"
uniform vec3 cor = vec3(0.94, 0.63, 0.19);
uniform float idade = 0.0;      // 0..1 a erosão varre pelo eixo
uniform float quebra = 0.0;     // 0..1 estilhaça (células somem com beirada clara)
uniform float pulso = 0.0;      // 0..1 o corpo acende (a bomba do Lampejo)
uniform float forca = 1.0;
uniform float tempo = 0.0;
uniform vec3 eixo = vec3(0.0, 1.0, 0.0);   // direção da varredura (mundo, normalizada)
uniform vec3 base = vec3(0.0);             // origem da varredura
uniform float alcance = 1.3;               // comprimento da varredura (m)
varying vec3 wn;
varying vec3 wp;
void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	float fr = 1.0 - clamp(dot(n, V), 0.0, 1.0);
	// varredura: s = 0 no começo do eixo, 1 no fim; o ruído deixa a frente da erosão rasgada
	float s = clamp(dot(wp - base, eixo) / alcance, 0.0, 1.0);
	float nz = vnoise3(wp * 7.0) * 0.6 + vnoise3(wp * 17.0 + 3.1) * 0.4;
	float lim = idade * 1.4 - 0.2;
	float frente = s * 0.75 + nz * 0.35;
	if (frente < lim) discard;
	float beira = 1.0 - smoothstep(0.0, 0.08, frente - lim);
	// estilhaço: células da superfície somem em ordem sorteada, com beirada clara
	vec3 cel = floor(wp * 9.0);
	float hc = h31(cel);
	if (quebra > 0.0 && hc < quebra * 1.1) discard;
	float bq = quebra > 0.0 ? 1.0 - smoothstep(0.0, 0.12, hc - quebra * 1.1) : 0.0;
	// corpo: véu fraco, borda em 2 degraus, faixas horizontais que sobem devagar
	float faixa = step(0.72, fract(wp.y * 16.0 - tempo * 1.5));
	float k = 0.1 + 0.06 * faixa + step(0.45, fr) * 0.32 + step(0.72, fr) * 0.5;
	k += pulso * (0.35 + 0.4 * step(0.45, fr));
	vec3 c = cor * k + vec3(1.0) * step(0.86, fr) * 0.18;
	c += mix(cor, vec3(1.0), 0.6) * (beira * 0.9 + bq * 1.2);
	vec4 fg = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(c * forca * (1.0 - fg.a));
}
