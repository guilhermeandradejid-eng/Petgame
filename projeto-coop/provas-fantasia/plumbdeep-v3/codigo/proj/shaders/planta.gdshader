// Rodada 2 (cenário): FLORA balançando (samambaias e fios pendentes de musgo e raiz). Mesma mão da grama:
// gradiente da base escura para a ponta clara, variação por mancha, oclusão na base, luz pintada. O vento é o campo
// comum; os fios pendentes balançam como pêndulo (mais embaixo) e se abrem na respiração do abismo.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, world_vertex_coords;
#include "res://shaders/comum.gdshaderinc"
uniform vec3 base_cor = vec3(0.012, 0.022, 0.016);
uniform vec3 meio_cor = vec3(0.035, 0.07, 0.04);
uniform vec3 ponta_cor = vec3(0.09, 0.15, 0.075);
uniform float pendente = 0.0;     // 1: fio que pende (UV.y = 0 na âncora, 1 na ponta de baixo)
uniform float altura = 0.5;
uniform float vento_k = 1.0;
uniform float nevoa_k = 1.0;
varying vec3 wp;
varying float hh;
varying float mancha;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[1].xyz);
	hh = UV.y;
	vec3 vf = vento_campo(o.xz);
	float ph = COLOR.r * 6.283 + dot(o.xz, vec2(1.3, 0.7));
	if (pendente > 0.5) {
		float k = hh * hh * altura * s * vento_k;
		vec2 sw = vf.xy * 0.6 + vec2(sin(vento.w * 1.4 + ph), cos(vento.w * 1.1 + ph * 0.7)) * 0.12;
		VERTEX.xz += sw * k;
		VERTEX.y += length(sw) * k * 0.25;
	} else {
		float k = pow(hh, 1.6) * altura * s * vento_k;
		vec2 sw = vf.xy * 0.7 + vec2(sin(vento.w * 2.6 + ph), cos(vento.w * 2.2 + ph)) * 0.05;
		VERTEX.xz += sw * k;
		VERTEX.y -= length(sw) * k * 0.3;
		VERTEX += desloc_choque(o, hh, altura * s * 1.5);
		vec2 ps = desloc_passos(o, hh) * hh * altura * s * 2.5;
		VERTEX.xz += ps;
	}
	wp = VERTEX;
	mancha = vnoise(o.xz * 0.3 + COLOR.g * 3.0);
}
void fragment() {
	float t = hh;
	vec3 c = t < 0.4 ? mix(base_cor, meio_cor, t / 0.4) : mix(meio_cor, ponta_cor, (t - 0.4) / 0.6);
	if (pendente > 0.5) c = mix(ponta_cor, base_cor * 1.5, t * t * 0.6);
	c *= 0.78 + 0.44 * mancha;
	c *= 0.85 + 0.3 * COLOR.r;
	float nerv = 1.0 - abs(UV.x * 2.0 - 1.0);
	c *= 0.9 + 0.18 * smoothstep(0.5, 0.95, nerv);
	if (pendente < 0.5) c *= mix(0.55, 1.0, smoothstep(0.0, 0.25, t));
	c = pocas(c, wp, 1.0);
	c = pocas_frias(c, wp);
	c = clarao(c, wp, vec3(0.0, 1.0, 0.0));
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	f.a *= nevoa_k;
	ALBEDO = saida(mix(c, f.rgb, f.a));
}
