// v4 (props): VÉU DO SELO DE ARENA. Cortina vertical aditiva em magenta (a cor reservada para perigo) entre os
// espinhos de pedra: faixas que sobem, borda de baixo mais forte (a luz nasce do chão) e bordas laterais que somem.
// 'k' acende e apaga (entrada e saída do selo). UV do QuadMesh: x através, y = 0 em cima.
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, cull_disabled, depth_draw_never, fog_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform vec3 cor : source_color = vec3(0.941, 0.235, 0.62);
uniform float k = 1.0;
uniform float forca = 0.55;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float x = UV.x, y = 1.0 - UV.y;
	float lados = smoothstep(0.0, 0.12, x) * smoothstep(1.0, 0.88, x);
	float sobe = fract(y * 2.2 - TIME * 0.55 + vnoise(vec2(x * 6.0, 0.0)) * 0.6);
	float faixa = smoothstep(0.0, 0.08, sobe) * smoothstep(0.45, 0.1, sobe);
	float fios = smoothstep(0.55, 0.9, vnoise(vec2(x * 26.0, y * 2.0 - TIME * 1.2)));
	float pe = smoothstep(0.35, 0.0, y);
	float topo = smoothstep(1.0, 0.55, y);
	float a = (0.18 + faixa * 0.45 + fios * 0.3 + pe * 0.9) * topo * lados * k * forca;
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(entrada(cor) * a * (1.0 - f.a * 0.6));
}
