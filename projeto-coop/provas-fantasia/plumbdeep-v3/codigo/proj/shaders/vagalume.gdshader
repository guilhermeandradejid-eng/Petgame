// Rodada 2 (cenário): VAGALUMES e ESPOROS-LUZ (MultiMesh de cartões, 1 chamada). Cada um vaga em volta da própria
// origem (soma de senos lenta, sobe e desce), pisca em pulsos curtos com pausa, e a respiração do abismo os leva
// na direção da rajada. Ponto macio com miolo claro, tamanho mínimo em pixel; alfa baixo para não competir com o
// combate.
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, cull_disabled, depth_draw_never, fog_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform vec3 cor = vec3(0.75, 1.0, 0.35);
uniform float forca = 1.0;
uniform float tam = 0.035;
uniform float raio = 1.2;
uniform float px_min = 0.0012;
uniform float piscar = 1.0;        // 1: pisca (vagalume); 0: brilho contínuo que respira (esporo-luz)
varying vec3 wp;
varying float a;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float rnd = fract(sin(dot(o.xz + o.y, vec2(12.9898, 78.233)) + float(INSTANCE_ID) * 0.37) * 43758.5453);
	float t = vento.w + rnd * 50.0;
	vec3 p = o + vec3(sin(t * 0.31 + rnd * 7.0) + 0.5 * sin(t * 0.73 + rnd * 3.0), 0.35 * sin(t * 0.47 + rnd * 11.0) + 0.2 * sin(t * 1.1), cos(t * 0.27 + rnd * 5.0) + 0.5 * cos(t * 0.61 + rnd * 2.0)) * raio * 0.6;
	p.xz += rajada.zw * rajada.x * (0.8 + rnd) * 0.9;
	p.y += rajada.x * 0.35 * rnd;
	float bl = 0.5 + 0.5 * sin(t * (1.2 + rnd));
	float pis = smoothstep(0.55, 0.95, sin(t * (0.9 + 0.7 * rnd) + rnd * 20.0));
	a = mix(0.35 + 0.65 * bl, 0.08 + 0.92 * pis, piscar);
	float s = tam * length(MODEL_MATRIX[0].xyz) * (0.75 + 0.5 * a);
	s = max(s, length(p - CAMERA_POSITION_WORLD) * px_min);
	wp = p;
	vec3 v = p + INV_VIEW_MATRIX[0].xyz * VERTEX.x * s + INV_VIEW_MATRIX[1].xyz * VERTEX.y * s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v, 1.0);
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float halo = pow(clamp(1.0 - d, 0.0, 1.0), 2.2);
	float miolo = smoothstep(0.28, 0.0, d);
	vec3 c = cor * halo * 0.7 + mix(cor, vec3(1.0), 0.6) * miolo;
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(c * a * forca * (1.0 - f.a * 0.8));
}
