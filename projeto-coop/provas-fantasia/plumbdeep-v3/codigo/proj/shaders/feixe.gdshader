// Feixe de luz (god ray) pelos rasgos do teto e a Coluna do Meio-Dia. Rodada 2: deixou de ser um cilindro chapado.
// A luz é feita de RAIOS: estrias verticais pelo ângulo em volta do eixo (frente e verso do cilindro se cruzam e
// dão paralaxe), borda que se desfaz (fresnel mais duro), poeira que desce devagar dentro do feixe com pontinhos que
// cintilam, ruído que rola e altura com fade em cima e embaixo. No PC o FogVolume/SpotLight somam o volume.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, world_vertex_coords, fog_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform float forca = 0.5;
uniform vec3 cor : source_color = vec3(0.9, 0.78, 0.48);
uniform float y0 = -135.0;
uniform float y1 = 280.0;
uniform float estrias = 7.0;
varying vec3 wp;
varying vec3 wn;
varying vec3 eixo;
varying float raio;
void vertex() {
	wp = VERTEX; wn = NORMAL;
	eixo = MODEL_MATRIX[3].xyz;
	raio = length(MODEL_MATRIX[0].xyz);
}
void fragment() {
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	float facing = abs(dot(normalize(wn), V));
	float core = pow(facing, 2.6);
	float t = vento.w;
	float ang = atan(wp.z - eixo.z, wp.x - eixo.x);
	float h = smoothstep(y0, y0 + (y1 - y0) * 0.12, wp.y) * (1.0 - smoothstep(y1 - (y1 - y0) * 0.25, y1, wp.y));
	float yy = wp.y / max(y1 - y0, 1.0);
	// raios: estrias pelo ângulo, que vivem devagar (o ruído rola no tempo)
	float e = vnoise(vec2(ang * estrias, yy * 2.0 - t * 0.03)) * 0.65 + vnoise(vec2(ang * estrias * 2.7 + 3.0, yy * 5.0 + t * 0.05)) * 0.35;
	float raios = 0.25 + 1.25 * smoothstep(0.35, 0.85, e);
	// poeira: manchas que descem e pontinhos que cintilam
	float po = vnoise(vec2(ang * 3.0, yy * 14.0 + t * 0.12)) ;
	vec2 g = vec2(ang * 40.0, wp.y * 1.5 / max(raio, 0.5) + t * 0.6);
	float pisca = step(0.992, h21(floor(g))) * (0.5 + 0.5 * sin(t * 6.0 + h21(floor(g) + 3.0) * 30.0));
	float k = core * raios * (0.7 + 0.5 * po) * h * forca + pisca * h * forca * 1.5 * core;
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(cor * k * (1.0 - f.a * 0.6));
}
