// Emissivo pintado v3: chama, geodo, brasas, isca, fungos, frascos de resina. As cores escuras (boca) são o ponto
// de perigo: brilham fraco em magenta-vinho e acendem no magenta reservado na telegrafia ('perigo').
shader_type spatial;
render_mode unshaded, shadows_disabled, world_vertex_coords;
#include "res://shaders/comum.gdshaderinc"
uniform float energia = 1.7;
uniform float acende = 1.0;       // 0 apagado (isca na telegrafia)
uniform float perigo = 0.0;       // 0..1 -> magenta
uniform vec3 magenta : source_color = vec3(0.941, 0.235, 0.62);
uniform vec3 apagado : source_color = vec3(0.12, 0.1, 0.12);
uniform float pulso = 0.15;       // respiração da luz (fungos, brasa, geodo)
uniform float tremor = 0.0;       // chama: tremida rápida
uniform float flash_k = 0.0;
varying vec3 wp;
void vertex() { wp = VERTEX; }
void fragment() {
	vec3 c = COLOR.rgb;
	float boca = step(luma(c), 0.05);
	float ph = dot(wp, vec3(2.1, 1.3, 1.7));
	float pul = 1.0 + pulso * sin(TIME * 2.2 + ph) + tremor * (sin(TIME * 23.0 + ph) * 0.5 + sin(TIME * 37.0) * 0.5);
	float e = energia * acende * pul;
	vec3 o = mix(entrada(apagado) * (0.6 + 0.4 * c), c * e, clamp(acende, 0.0, 1.0));
	vec3 ob = mix(c * 3.0 + entrada(magenta) * 0.22, entrada(magenta) * (2.2 + 0.6 * sin(TIME * 18.0)), perigo);
	o = mix(o, ob, boca);
	o = mix(o, vec3(2.0), flash_k);
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(o, f.rgb, f.a * 0.6));
}
