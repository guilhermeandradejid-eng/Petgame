// Rodada 2 (cenário): FAUNA AMBIENTE em MultiMesh (1 chamada por espécie). Todo o movimento é no vértice, pelo tempo
// global (vento.w), igual nos dois renderers e sem CPU. A origem da instância é a âncora do bicho:
//   tipo 0  mariposa: orbita a lanterna (origem) batendo as asas rápido, cada uma num raio e ritmo
//   tipo 1  morcego:  cruza o fundo na direção do eixo X da instância, a cada 6-10 s, alternando bater e planar
//   tipo 2  sapo-luz: pula para lá e para cá a cada 4-7 s (achata ao cair), o papo aceso infla e pulsa
//   tipo 3  besouro:  anda em círculos com paradas; a carapaça muda de cor com o ângulo (iridescente)
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform int tipo = 0;
uniform vec3 cor = vec3(0.05, 0.05, 0.05);
uniform vec3 cor_luz = vec3(0.6, 0.9, 0.3);
uniform float vao = 30.0;          // morcego: comprimento do voo (m)
uniform float nevoa_k = 1.0;
varying vec3 wp;
varying vec3 wn;
varying float acende;
float hs(float x) { return fract(sin(x * 91.3458) * 47453.5453); }
mat3 yaw_m(float a) { float c = cos(a), s = sin(a); return mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c)); }
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float sc = length(MODEL_MATRIX[0].xyz);
	float rnd = hs(dot(o, vec3(12.9898, 78.233, 37.719)) + float(INSTANCE_ID) * 0.618);
	float t = vento.w;
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	vec3 pos = o;
	float yaw = 0.0;
	acende = 0.0;
	if (tipo == 0) {
		float w = 1.6 + rnd * 1.4;
		float a = t * w * (rnd > 0.5 ? 1.0 : -1.0) + rnd * 6.283;
		float r = 0.16 + 0.22 * rnd + 0.05 * sin(t * 3.1 + rnd * 9.0);
		pos = o + vec3(cos(a) * r, 0.08 * sin(t * 2.3 + rnd * 7.0) + 0.05 * sin(t * 7.0 + rnd * 3.0), sin(a) * r);
		yaw = -a + (rnd > 0.5 ? 0.0 : 3.14159);
		float bate = sin(t * 38.0 + rnd * 20.0);
		v.y += abs(v.x) * bate * 1.4;
		v.x *= 0.75 + 0.25 * abs(bate);
	} else if (tipo == 1) {
		float P = 6.0 + 4.0 * rnd;
		float u = fract(t / P + rnd);
		vec3 dir = normalize(MODEL_MATRIX[0].xyz);
		vec3 lat = normalize(cross(vec3(0.0, 1.0, 0.0), dir));
		pos = o + dir * (u - 0.5) * vao + vec3(0.0, sin(u * 6.283 * 1.5 + rnd * 4.0) * 1.2, 0.0) + lat * sin(u * 9.0 + rnd) * 1.5;
		yaw = atan(dir.x, dir.z) + 3.14159;
		float plana = smoothstep(0.2, 0.6, sin(t * 1.7 + rnd * 10.0));
		float bate = sin(t * 16.0 + rnd * 30.0) * (1.0 - plana * 0.85);
		v.y += pow(abs(v.x) / max(sc, 1e-3) * sc, 1.0) * bate * 1.1;
		v.x *= 0.8 + 0.2 * abs(bate);
	} else if (tipo == 2) {
		float P = 4.0 + 3.0 * rnd;
		float q = t / P + rnd;
		float k = fract(q);
		float lado = mod(floor(q), 2.0) * 2.0 - 1.0;
		float pulo = smoothstep(0.0, 0.08, k);                // 0..1 durante o pulo
		float ar = k < 0.08 ? sin(k / 0.08 * 3.14159) : 0.0;
		yaw = rnd * 6.283 + (lado > 0.0 ? 0.0 : 3.14159);
		vec3 fw = yaw_m(yaw) * vec3(0.0, 0.0, -1.0);
		pos = o + fw * (pulo - 0.5) * 0.22 * lado * -1.0 + vec3(0.0, ar * 0.09, 0.0);
		float pouso = k > 0.08 && k < 0.12 ? sin((k - 0.08) / 0.04 * 3.14159) : 0.0;
		v.y *= 1.0 - 0.25 * pouso + 0.2 * ar;
		v.xz *= 1.0 + 0.15 * pouso;
		float papo = 0.5 + 0.5 * sin(t * 3.0 + rnd * 9.0);
		if (COLOR.r > 0.9) {
			vec3 cpapo = vec3(0.0, 0.014, -0.042);
			v = cpapo + (v - cpapo) * (0.8 + 0.7 * papo);
		}
		acende = COLOR.r > 0.5 ? (0.55 + 0.45 * papo) : (COLOR.r > 0.4 ? 0.5 : 0.0);
	} else {
		float sp = 0.25 + 0.2 * rnd;
		float para = smoothstep(0.3, 0.6, sin(t * 0.5 + rnd * 20.0));
		float a = t * sp * (1.0 - para * 0.9) * (rnd > 0.5 ? 1.0 : -1.0) + rnd * 6.283;
		float r = 0.18 + 0.15 * rnd;
		pos = o + vec3(cos(a) * r, 0.0, sin(a) * r);
		yaw = -a + (rnd > 0.5 ? 3.14159 : 0.0);
		if (COLOR.b < 0.5 && COLOR.r < 0.5) v.y += sin(t * 20.0 + v.z * 300.0) * 0.002 * (1.0 - para);
	}
	mat3 R = yaw_m(yaw);
	wp = pos + R * (v * sc);
	wn = R * n;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
}
void fragment() {
	vec3 n = normalize(wn);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 c = cor * (0.7 + 0.5 * smoothstep(-0.3, 0.9, n.y));
	if (tipo == 0) {
		// asas empoeiradas, claras contra o escuro, aquecidas pela lanterna
		c = mix(c, vec3(0.11, 0.085, 0.06), COLOR.r) * (0.8 + 0.3 * abs(n.y));
		c += vec3(1.0, 0.6, 0.25) * 0.06 * COLOR.r;
	} else if (tipo == 1) {
		c *= 0.8;
		c += vec3(0.08, 0.1, 0.13) * pow(1.0 - abs(dot(n, V)), 3.0);
	} else if (tipo == 3 && COLOR.b > 0.5) {
		float fr = 1.0 - abs(dot(n, V));
		c = mix(vec3(0.02, 0.06, 0.07), vec3(0.09, 0.03, 0.12), fr) + vec3(0.2, 0.3, 0.32) * pow(max(dot(reflect(-V, n), normalize(vec3(0.3, 1.0, 0.2))), 0.0), 24.0);
	}
	c = pocas(c, wp, 1.0);
	c = pocas_frias(c, wp);
	c = clarao(c, wp, n);
	c += cor_luz * acende;
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	f.a *= nevoa_k;
	ALBEDO = saida(mix(c, f.rgb, f.a));
}
