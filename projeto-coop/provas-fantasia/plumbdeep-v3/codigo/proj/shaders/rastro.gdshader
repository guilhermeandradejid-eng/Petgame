// Rastro (smear) da arma: fita entre o meio e a ponta da arma nos últimos quadros; borda de fora mais forte.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/comum.gdshaderinc"
uniform vec3 cor : source_color = vec3(1.0, 0.9, 0.7);
void fragment() {
	float borda = smoothstep(0.0, 1.0, UV.y);
	float e = COLOR.a * (0.08 + 0.92 * pow(borda, 3.0));
	ALBEDO = saida(entrada(cor) * e * 0.9);
}
