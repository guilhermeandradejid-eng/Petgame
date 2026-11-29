// Rodada 2 (cenário): COGUMELOS BIOLUMINESCENTES e FLORES LUMINOSAS em cachos. COLOR.r = máscara de luz (lamelas e
// borda do chapéu acesas, topo apagado, haste fraca), COLOR.g = fase própria de cada cogumelo, COLOR.b = chapéu.
// A luz PULSA (cada um no seu ritmo, com uma onda lenta que corre pela colônia) e acende mais na respiração do
// abismo. Balançam de leve e achatam com o choque do golpe. No PC a luz passa de 1 e o glow pega.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, world_vertex_coords;
#include "res://shaders/comum.gdshaderinc"
uniform vec3 cor_base = vec3(0.020, 0.030, 0.036);
uniform vec3 cor_luz = vec3(0.25, 0.85, 0.80);
uniform float energia = 1.0;
uniform float altura = 0.2;
uniform float nevoa_k = 1.0;
varying vec3 wp;
varying float glow;
varying float hh;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[1].xyz);
	hh = UV.y;
	vec3 vf = vento_campo(o.xz);
	float ph = COLOR.g * 6.283;
	VERTEX.xz += (vf.xy * 0.25 + vec2(sin(vento.w * 1.9 + ph), cos(vento.w * 1.6 + ph)) * 0.04) * hh * hh * altura * s;
	VERTEX += desloc_choque(o, hh, altura * s * 2.0);
	wp = VERTEX;
	float onda = sin(vento.w * 0.9 - dot(o.xz, vec2(0.35, 0.2)));
	float pulso = 0.5 + 0.5 * sin(vento.w * (1.4 + COLOR.g) + ph);
	glow = COLOR.r * (0.45 + 0.4 * pulso + 0.25 * onda + 0.5 * rajada.x);
}
void fragment() {
	vec3 c = cor_base * (0.7 + 0.6 * hh);
	c = mix(c, cor_base * 1.6, COLOR.b * smoothstep(0.7, 1.0, hh));   // topo do chapéu pega a chave fria
	c = pocas(c, wp, 1.0);
	c = clarao(c, wp, vec3(0.0, 1.0, 0.0));
	vec3 L = cor_luz * glow * energia;
	// miolo da luz mais claro (lamelas quase brancas no pico)
	L += vec3(0.9, 1.0, 0.95) * smoothstep(0.85, 1.4, glow) * 0.35 * energia;
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	f.a *= nevoa_k;
	ALBEDO = saida(mix(c + L, f.rgb, f.a * (1.0 - 0.4 * min(glow, 1.0))));
}
