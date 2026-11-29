// v3 r2b (fim): FEIXE de luz sagrada fino. Substitui os pilares-cilindro grossos (e o FogVolume de 0,6 m) que liam
// como colunas amarelas chapadas. Cada feixe é um quad virado para a câmera só em torno do eixo vertical:
// - perfil transversal em duas gaussianas: núcleo quase branco de 1-2 px e halo dourado estreito (a ~22%);
// - ENTRADA: o feixe DESCE do escuro do teto até o chão ('descida' 0->1) com uma cabeça mais clara na frente;
// - estrias de ruído que rolam para baixo só no halo, fade longo para cima (não tem "tampa"), fade curto no chão;
// - SAÍDA: o perfil afina (até ~1/3) e o feixe se desfaz por erosão de ruído ('saida' 0->1).
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, blend_add, world_vertex_coords;
#include "res://shaders/comum.gdshaderinc"
uniform float forca = 0.0;
uniform float tempo = 0.0;
uniform float semente = 0.0;
uniform float descida = 1.0;
uniform float saida_t = 0.0;
uniform float largura = 0.42;
uniform float altura = 4.6;
uniform vec3 cor : source_color = vec3(1.0, 0.84, 0.5);
varying vec3 wp;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 d = cam - o; d.y = 0.0;
	d = length(d) > 1e-4 ? normalize(d) : vec3(0.0, 0.0, 1.0);
	vec3 dir = vec3(d.z, 0.0, -d.x);
	VERTEX = o + dir * (UV.x - 0.5) * largura + vec3(0.0, (1.0 - UV.y) * altura, 0.0);
	wp = VERTEX;
}
void fragment() {
	float u = (UV.x - 0.5) * 2.0;
	float y = 1.0 - UV.y;
	float wk = 1.0 + 2.0 * saida_t;                       // afina na saída
	float nucleo = exp(-pow(u * 16.0 * wk, 2.0));
	float halo = exp(-pow(u * 3.4 * wk, 2.0));
	// estrias que rolam para baixo (só no halo; o núcleo fica limpo)
	float n = vnoise(vec2(u * 2.5 + semente * 3.1, y * 7.0 + tempo * 3.2)) * 0.6 + vnoise(vec2(u * 6.0 - semente, y * 16.0 + tempo * 5.0)) * 0.4;
	halo *= 0.35 + 0.9 * smoothstep(0.3, 0.75, n);
	// entrada: só aparece o trecho já "desenhado" (de cima até a frente), com cabeça clara
	float frente = 1.0 - descida;
	float vis = smoothstep(frente - 0.004, frente + 0.03, y);
	float cabeca = exp(-pow((y - frente) * 22.0, 2.0)) * (1.0 - smoothstep(0.8, 1.0, descida)) * step(0.001, descida);
	// fades de altura: longo para cima (sobe para o escuro), curto no chão
	float fade = smoothstep(1.0, 0.4, y) * smoothstep(0.0, 0.035, y);
	// saída por erosão
	float e = vnoise(vec2(u * 3.0 + semente * 7.0, y * 13.0 - tempo * 2.0)) * 0.7 + vnoise(vec2(y * 31.0, semente)) * 0.3;
	float er = smoothstep(saida_t * 1.05 - 0.08, saida_t * 1.05, e);
	float a = forca * er * (vis * fade * (nucleo * 1.0 + halo * 0.2) + cabeca * (nucleo * 1.8 + halo * 0.5) * smoothstep(0.0, 0.05, y));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	a *= 0.7;
#endif
	vec3 c = mix(cor, vec3(1.0, 0.98, 0.92), nucleo * 0.8);
	vec4 fg = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(entrada(c) * a * (1.0 - fg.a));
}
