// v4 (cenário que fere): AVISO DE PERIGO no chão (estalactite que cai). k de 0 a 1 = antecipação: a sombra escura
// cresce até o anel magenta do perigo (cor reservada), que pisca cada vez mais rápido; k de 1 a 2,2 = depois do
// impacto: um anel de poeira que se abre e some. Recortado (sem degradê), como o resto dos avisos do jogo.
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform float k = 0.0;
uniform vec3 magenta : source_color = vec3(0.941, 0.235, 0.62);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p) / 0.833;          // o quad tem 2,4 raios: r = 1 no raio do perigo
	float aw = fwidth(r) * 1.5;
	float antes = step(k, 1.0);
	float sk = clamp(k, 0.0, 1.0);
	float sombra = (1.0 - smoothstep(sk * 0.95 - aw, sk * 0.95 + aw, r)) * (0.35 + 0.3 * sk) * antes;
	float pisca = 0.65 + 0.35 * step(0.0, sin(sk * sk * 46.0));
	float anel = (1.0 - smoothstep(0.035, 0.035 + aw, abs(r - 1.0))) * antes * pisca;
	float depois = clamp(k - 1.0, 0.0, 1.2);
	float poeira = (1.0 - smoothstep(0.08, 0.08 + aw, abs(r - (0.55 + depois * 0.8)))) * (1.0 - antes) * (1.0 - depois / 1.2);
	vec3 c = mix(vec3(0.0), entrada(magenta) * 1.3, anel);
	c = mix(c, vec3(0.3, 0.28, 0.26), poeira);
	ALBEDO = saida(c);
	ALPHA = clamp(sombra + anel + poeira * 0.7, 0.0, 1.0);
}
