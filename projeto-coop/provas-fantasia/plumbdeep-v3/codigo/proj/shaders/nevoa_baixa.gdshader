// Rodada 2 (cenário): NÉVOA BAIXA que rasteja pelo chão. Camadas de cartões deitados a poucos palmos do chão,
// ruído que rola a ~0,2 m/s na direção do vento (duas escalas, sentidos diferentes), fiapos que se abrem e fecham,
// some na borda do cartão e perto da câmera. Na respiração do abismo ela corre mais e engrossa. No PC a borda com
// o chão se desfaz pela profundidade (sem linha de corte); no iPhone o alfa é baixo e a camada fica rente.
shader_type spatial;
render_mode unshaded, blend_mix, shadows_disabled, cull_disabled, depth_draw_never, fog_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform sampler2D tela_prof : hint_depth_texture, filter_nearest;
uniform vec3 cor = vec3(0.10, 0.13, 0.17);
uniform float densidade = 0.35;
uniform float escala = 0.18;
uniform float prof_suave = 0.0;     // 1 no PC: amacia o encontro com o chão pela profundidade
uniform float fase = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 dir = normalize(vento.xy + vec2(1e-4));
	float t = vento.w;
	float corre = 0.2 + rajada.x * 0.6;
	vec2 p = wp.xz * escala;
	float n = vnoise(p - dir * t * corre * escala * 1.0 + fase) * 0.55
		+ vnoise(p * 2.3 + vec2(-dir.y, dir.x) * t * 0.08 + fase * 3.0) * 0.3
		+ vnoise(p * 5.0 - dir * t * 0.35) * 0.15;
	float fiapo = smoothstep(0.5, 0.8, n);
	vec2 e = min(UV, 1.0 - UV);
	float borda = smoothstep(0.0, 0.22, min(e.x, e.y));
	float perto = smoothstep(2.0, 7.0, length(wp - CAMERA_POSITION_WORLD));
	float a = fiapo * borda * perto * densidade * (1.0 + rajada.x * 0.6);
	if (prof_suave > 0.5) {
		float dz = texture(tela_prof, SCREEN_UV).r;
		vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dz, 1.0);
		float cena = -vp.z / vp.w;
		float eu = -VERTEX.z;
		a *= smoothstep(0.0, 0.35, cena - eu);
	}
	// luz: as poças quentes e frias tingem a névoa por baixo
	vec3 c = pocas(cor, wp - vec3(0.0, 0.2, 0.0), 1.0);
	c = pocas_frias(c, wp);
	c = clarao(c, wp, vec3(0.0, 1.0, 0.0));
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(c, f.rgb, f.a * 0.5));
	ALPHA = clamp(a, 0.0, 0.85);
}
