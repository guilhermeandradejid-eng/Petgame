// Rodada 2 (cenário): MADEIRA da guilda (postes, guincho). As vigas saem do Blender com UV em metros (u em volta,
// v ao longo do veio), então o veio corre pela viga. Textura pintada por código (cen_madeira: valor, cavidade,
// nós, altura + normal): lenho tardio, nós, rachas e fibras; chanfros gastos e claros (UV2.y = 1 nas faces do
// chanfro), topo cortado com anéis, pregos de ferro com escorrido de ferrugem, sujeira e musgo no pé. Fosca, luz
// pintada como o resto do mundo (chave fria de cima, poças quentes) e a luz real somando até ±20%.
shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform sampler2D tex_madeira : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_madeira_n : filter_linear_mipmap, repeat_enable;
uniform float real_k = 0.2;
uniform float tom = 0.72;
uniform vec2 escala = vec2(1.6, 0.45);      // repetições por metro (u, v)
uniform vec3 luz_dir = vec3(0.35, 1.0, 0.3);
uniform vec3 ferrugem = vec3(0.16, 0.06, 0.025);
uniform vec3 musgo = vec3(0.035, 0.06, 0.03);
uniform float nevoa_k = 1.0;
varying vec3 wp;
varying vec3 wn;
varying float base_y;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	base_y = MODEL_MATRIX[3].y;
}
vec3 sat(vec3 c, float s) { return mix(vec3(luma(c)), c, s); }
void fragment() {
	vec3 N = normalize(wn);
	vec2 uv = UV * escala;
	bool topo = UV.y > 40.0;          // tampas: anéis de crescimento
	vec4 d = texture(tex_madeira, uv);
	vec2 tn = texture(tex_madeira_n, uv).xy * 2.0 - 1.0;
	// referencial de tangente pelas derivadas (cotangente)
	vec3 dp1 = dFdx(wp), dp2 = dFdy(wp);
	vec2 du1 = dFdx(uv), du2 = dFdy(uv);
	vec3 p2 = cross(dp2, N), p1 = cross(N, dp1);
	vec3 T = p2 * du1.x + p1 * du2.x;
	vec3 B = p2 * du1.y + p1 * du2.y;
	float im = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-12));
	vec3 n = normalize(N + (T * im * tn.x - B * im * tn.y) * 0.9);
	vec3 base = mix(vec3(luma(vc(COLOR.rgb))), vc(COLOR.rgb), 0.62) * tom;   // madeira velha: cinza, fosca
	vec3 L = normalize(luz_dir);
	// valor da textura: veio, nós e fibras
	vec3 P = base * (0.45 + 1.1 * d.r);
	P = mix(P, P * vec3(0.55, 0.5, 0.48), d.b * 0.7);                      // nós mais escuros
	if (topo) {
		float r = length(fract(UV * 0.5) - 0.5);
		float an = 0.5 + 0.5 * sin(r * 140.0 + vnoise(UV * 6.0) * 3.0);
		P = base * (0.8 + 0.25 * an) * vec3(1.08, 1.0, 0.92);
		P = mix(P, P * 0.45, smoothstep(0.03, 0.0, abs(fract(atan(UV.y - 50.0, UV.x) * 1.3) - 0.5)) * 0.4);
	}
	// luz pintada: chave fria de cima + relevo do normal; ventre escuro e frio
	float k = dot(n, L);
	float v = smoothstep(-0.4, 0.95, k);
	P *= mix(vec3(0.42, 0.45, 0.55), vec3(1.15, 1.12, 1.1), v);
	P *= 1.0 + (dot(n, L) - dot(N, L)) * 1.4;
	P = mix(P, P * vec3(0.35, 0.36, 0.45), (1.0 - d.g) * 0.8);             // rachas e sulcos
	// chanfros gastos: madeira mais clara e lisa nas quinas
	float ch = clamp(UV2.y, 0.0, 1.0);
	float gasto = ch * smoothstep(0.35, 0.8, d.g + vnoise(uv * 9.0) * 0.4);
	P = mix(P, mix(vec3(luma(P)), P, 0.4) * 1.5 + 0.012, gasto * 0.55);
	// pregos: cabeças de ferro em fileiras ao longo da viga, com escorrido de ferrugem para baixo
	vec2 g = vec2(UV.x * 2.2, UV.y / 0.85);
	vec2 gi = floor(g), gf = fract(g) - 0.5;
	float tem = step(0.55, h21(gi + 3.0)) * (1.0 - float(topo));
	float prego = smoothstep(0.075, 0.045, length(gf * vec2(1.0, 2.6))) * tem;
	float escorre = smoothstep(0.12, 0.0, abs(gf.x)) * smoothstep(0.0, -0.45, gf.y) * smoothstep(-0.5, -0.05, gf.y) * tem * smoothstep(0.4, 0.7, vnoise(vec2(UV.x * 30.0, UV.y * 3.0)));
	P = mix(P, P * 0.5 + ferrugem * 0.6, escorre * 0.55);
	vec3 ferro = vec3(0.05, 0.05, 0.055) * (0.7 + 0.8 * smoothstep(0.3, 0.9, dot(n, L)));
	P = mix(P, mix(ferro, ferrugem, 0.4), prego);
	// pé do poste: sujeira e musgo que sobe da terra úmida
	float pe = smoothstep(0.55, 0.0, wp.y - base_y);
	P = mix(P, P * vec3(0.55, 0.55, 0.6), pe * 0.6);
	float mm = smoothstep(0.3, 0.0, wp.y - base_y) * smoothstep(0.5, 0.75, vnoise(vec2(UV.x * 9.0, UV.y * 4.0)) * 0.75 + d.a * 0.25);
	P = mix(P, musgo * (0.8 + 0.4 * v), mm * 0.8);
	P = pocas(P, wp, 1.0);
	P = pocas_frias(P, wp);
	P = clarao(P, wp, n);
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	f.a *= nevoa_k;
	ALBEDO = saida(P * real_k * (1.0 - f.a));
	EMISSION = saida(mix(P * (1.0 - real_k), f.rgb, f.a));
	ROUGHNESS = 1.0;
}
void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += min(LIGHT_COLOR / PI * ATTENUATION * (0.3 + 0.7 * nl), vec3(1.2));
}
