// A Respiração do abismo: esporos que sobem (MultiMesh de cartões, 1 chamada de desenho). A posição anima no
// vértice pelo tempo global (vento.w), igual nos dois renderers e sem CPU. Forma cel: miolo claro, corpo na cor e
// beirada recortada; o brilho pulsa por esporo. Tamanho mínimo em pixels para os de longe não sumirem.
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, cull_disabled, depth_draw_never, fog_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform float altura = 30.0;
uniform float vel = 0.5;
uniform float tam = 0.05;
uniform float px_min = 0.0016;
uniform float deriva = 0.6;
uniform vec3 cor = vec3(0.35, 0.85, 0.78);
uniform vec3 miolo = vec3(0.85, 1.0, 0.92);
uniform float forca = 1.0;
varying vec3 wp;
varying float a;
varying float rnd;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	rnd = fract(sin(dot(o.xz + o.y, vec2(12.9898, 78.233))) * 43758.5453);
	float t = vento.w;
	float y = mod(t * vel * (0.55 + 0.9 * rnd) + rnd * altura, altura);
	vec3 p = o + vec3(sin(t * 0.37 + rnd * 21.0) * deriva + vento.x * y * 0.03, y, cos(t * 0.29 + rnd * 13.0) * deriva + vento.y * y * 0.03);
	p.xz += rajada.zw * rajada.x * y * 0.12;
	a = smoothstep(0.0, 0.12 * altura, y) * smoothstep(altura, 0.7 * altura, y);
	a *= 0.55 + 0.45 * sin(t * (1.5 + 2.0 * rnd) + rnd * 40.0);
	float s = length(MODEL_MATRIX[0].xyz) * tam;
	float dist = length(p - CAMERA_POSITION_WORLD);
	s = max(s, dist * px_min);
	wp = p;
	vec3 v = p + INV_VIEW_MATRIX[0].xyz * VERTEX.x * s + INV_VIEW_MATRIX[1].xyz * VERTEX.y * s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v, 1.0);
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float aw = fwidth(d) * 1.5;
	float corpo = 1.0 - smoothstep(0.8 - aw, 0.8 + aw, d);
	float m = 1.0 - smoothstep(0.32 - aw, 0.32 + aw, d);
	vec3 c = mix(cor * 0.55, miolo, m) * corpo;
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(c * a * forca * (1.0 - f.a * 0.8));
}
