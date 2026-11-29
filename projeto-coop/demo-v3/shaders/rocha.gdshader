// Rocha desenhada (v3): cada plano lascado recebe um tom chapado pela normal da faceta (derivada de tela), como
// um pintor que resolve a pedra em planos: topo claro e frio, flancos médios, ventre escuro e azulado. Estratos
// com junta escura e lábio claro, desgaste claro no chanfro das arestas vivas, oclusão assada nos vãos, escorrido
// de água abaixo das camadas, líquen pálido e musgo em almofada só onde a pedra deixa (face de cima e abrigo).
shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
#include "res://shaders/comum.gdshaderinc"
#include "res://shaders/tex_cenario.gdshaderinc"
uniform float tom = 1.0;
uniform float musgo_k = 1.0;
uniform float real_k = 0.2;
uniform float det = 1.0;            // escala do detalhe fino (1 = pedra de 1 a 2 m)
uniform vec3 musgo_a = vec3(0.030, 0.052, 0.030);
uniform vec3 musgo_b = vec3(0.062, 0.100, 0.045);
uniform vec3 liquen = vec3(0.26, 0.27, 0.19);
uniform vec3 luz_dir = vec3(0.35, 1.0, 0.3);
uniform float nevoa_k = 1.0;
// r2: textura de detalhe (estratos, fissuras, lascas, poros) em triplanar preso à rocha + normal; cáusticas da poça
uniform sampler2D tex_pedra : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_pedra_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_caustica : filter_linear_mipmap, repeat_enable;
uniform float tex_k = 1.0;
uniform float tex_esc = 0.5;
uniform vec4 poca_c = vec4(0.3, 0.2, 4.4, 3.0);
uniform float caustica_k = 0.0;
global uniform float dbg;
varying vec3 wp;
varying vec3 wn;
varying vec3 lp;
varying float esc;
varying vec3 v_oi;
void vertex() {
	v_oi = MODEL_MATRIX[3].xyz;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lp = VERTEX;
	esc = length(MODEL_MATRIX[0].xyz);
}
vec3 sat(vec3 c, float s) { return mix(vec3(luma(c)), c, s); }
float tri(vec3 p, vec3 n, float s) {
	vec3 w = abs(n); w /= (w.x + w.y + w.z);
	return vnoise(p.yz * s) * w.x + vnoise(p.xz * s) * w.y + vnoise(p.xy * s) * w.z;
}
void fragment() {
	vec3 ns = normalize(wn);
	vec3 nf = normalize(cross(dFdx(wp), dFdy(wp)));
	if (dot(nf, ns) < 0.0) nf = -nf;
	vec3 n = normalize(mix(ns, nf, 0.8));
	Tri TX;
	TX.d = vec4(0.5, 1.0, 0.0, 0.5); TX.n = ns;
	if (tex_k > 0.0) {
		TX = tri_cen(tex_pedra, tex_pedra_n, (wp - v_oi) + v_oi * 0.31, ns, tex_esc, 0.45, 0.45);
		n = normalize(n + (TX.n - ns) * tex_k * 1.2);
	}
	vec3 base = vc(COLOR.rgb) * tom;
	float ao = UV2.x;
	float cv = 1.0 - UV2.y;
	float ar = UV.x;
	// r1: estratos INCLINADOS por instância e quebrados por ruído (não listras horizontais empilhadas)
	vec3 oi = v_oi;
	float hi = fract(sin(dot(oi.xz, vec2(12.9898, 78.233))) * 43758.5);
	vec2 di = vec2(cos(hi * 6.283), sin(hi * 6.283));
	float est = (1.0 - UV.y) * (7.0 + 5.0 * hi) + dot(wp.xz - oi.xz, di) * (0.5 + 1.2 * hi)
		+ (vnoise(wp.xz * 1.7 + wp.y * 0.9) - 0.5) * 1.1 + (vnoise(wp.xy * 4.3) - 0.5) * 0.35;
	vec3 L = normalize(luz_dir);
	float d = dot(n, L);
	// planos: 4 tons por faceta, com o degrau amaciado (pintura, não pôster)
	float v = smoothstep(-0.35, 0.95, d);
	float q = floor(v * 4.0 + 0.5) / 4.0;
	v = mix(v, q, 0.55);
	vec3 sombra = base * vec3(0.42, 0.47, 0.6);
	vec3 meio = base * vec3(0.86, 0.9, 0.98);
	vec3 luz = sat(base, 0.8) * vec3(1.22, 1.3, 1.4) + 0.012;
	vec3 P = v < 0.5 ? mix(sombra, meio, v * 2.0) : mix(meio, luz, (v - 0.5) * 2.0);
	// ventre: faces viradas para baixo recebem rebatimento frio e escuro
	P = mix(P, base * vec3(0.3, 0.34, 0.44), smoothstep(-0.2, -0.8, n.y) * 0.6);
	// estratos: junta escura na base de cada camada e lábio claro no topo
	float fb = fract(est);
	float junta = smoothstep(0.07, 0.0, fb) * smoothstep(0.75, 0.2, n.y);
	float labio = smoothstep(0.86, 0.97, fb) * smoothstep(-0.1, 0.5, n.y);
	// escorrido: manchas verticais que descem de cada lábio (água que mina das juntas)
	float esc_n = vnoise(vec2((wp.x + wp.z) * 2.6 * det / max(esc, 0.3), wp.y * 0.25));
	float escorre = smoothstep(0.55, 0.8, esc_n) * smoothstep(0.6, 0.1, abs(n.y)) * (1.0 - fb) * 0.5;
	P *= 1.0 - escorre * 0.45;
	P = mix(P, P * 0.38 * vec3(0.9, 0.95, 1.1), junta * mix(0.85, 0.45, tex_k));
	P = mix(P, sat(P, 0.8) * 1.2 + 0.006, labio * mix(0.35, 0.08, tex_k));
	// grão fino: poros e pintas (pedra, não plástico)
	float g = tri(wp, ns, 9.0 * det) * 0.6 + tri(wp, ns, 23.0 * det) * 0.4;
	P *= 0.9 + 0.2 * g * (1.0 - tex_k * 0.6);
	float pinta = smoothstep(0.78, 0.84, tri(wp, ns, 14.0 * det));
	P = mix(P, P * 0.6, pinta * 0.6 * (1.0 - tex_k * 0.7));
	if (tex_k > 0.0) {
		// r2: valor da textura, relevo pela chave fria, cavidade escura e fria, lascas e quinas gastas claras
		P *= mix(1.0, 0.8 + 0.4 * TX.d.r, tex_k);
		P *= 1.0 + (dot(n, L) - dot(normalize(mix(ns, nf, 0.8)), L)) * 0.9 * tex_k;
		P = mix(P, P * vec3(0.3, 0.33, 0.42), (1.0 - TX.d.g) * 0.6 * tex_k);
		P = mix(P, sat(P, 0.75) * 1.4 + 0.008, TX.d.b * 0.5 * tex_k * (0.5 + 0.5 * smoothstep(-0.2, 0.6, n.y)));
	}
	// oclusão assada: lavagem fria nos vãos
	float w = 1.0 - smoothstep(0.55, 0.98, ao);
	P = mix(P, P * vec3(0.32, 0.36, 0.46), w * 0.75);
	// desgaste: chanfro das arestas vivas e convexas claras (mais forte em cima)
	float up = smoothstep(0.1, 0.8, n.y);
	float ed = clamp(ar, 0.0, 1.0) * (0.55 + 0.45 * up) + smoothstep(0.35, 0.9, cv) * 0.35;
	P = mix(P, sat(P, 0.7) * 1.45 + 0.015, clamp(ed, 0.0, 1.0) * 0.6);
	// líquen pálido em manchas nas faces de cima e de lado
	float lq = smoothstep(0.74, 0.78, vnoise(wp.xz * 7.0 * det + wp.y * 5.0)) * smoothstep(-0.1, 0.4, n.y) * (1.0 - w);
	P = mix(P, liquen * (0.7 + 0.4 * v), lq * 0.55);
	// musgo em almofada: aptidão assada (alfa) + ruído na borda + face de cima de verdade
	float am = COLOR.a * musgo_k;
	float br = tri(wp, ns, 5.0 * det) - 0.5;
	float mm = am + br * 0.55 + (smoothstep(0.35, 0.85, n.y) - 0.6) * 0.6 + (0.5 - TX.d.a) * 0.1 * tex_k;
	float aw = fwidth(mm) + 0.01;
	float m = smoothstep(0.42 - aw, 0.42 + aw, mm);
	float sombra_m = smoothstep(0.3, 0.42, mm) * (1.0 - m);
	P = mix(P, P * 0.55, sombra_m * 0.7);
	float tufo = tri(wp, ns, 16.0 * det);
	vec3 MC = mix(musgo_a, musgo_b, smoothstep(0.35, 0.75, tufo)) * (0.75 + 0.45 * v);
	MC = mix(MC, musgo_b * 1.7 + vec3(0.01, 0.012, 0.0), smoothstep(0.8, 0.9, tufo) * 0.45);
	MC *= 1.0 - w * 0.5;
	P = mix(P, MC, m);
	P = pocas(P, wp, 1.0);
	P = pocas_frias(P, wp);
	if (caustica_k > 0.0) {
		float rp = length((wp.xz - poca_c.xy) / poca_c.zw);
		float perto = smoothstep(2.0, 1.05, rp) * smoothstep(1.4, -0.2, wp.y) * smoothstep(-0.6, 0.4, n.y + 0.4);
		if (perto > 0.0) {
			float c1 = texture(tex_caustica, wp.xz * 0.55 + vec2(wp.y * 0.3) + vec2(0.03, 0.02) * vento.w).r;
			float c2 = texture(tex_caustica, rot2(wp.xz, 1.3) * 0.42 - vec2(0.025, 0.035) * vento.w + 0.5).r;
			P += vec3(0.25, 0.42, 0.45) * pow(min(c1, c2) * 1.6, 2.0) * perto * 0.09 * caustica_k;
		}
	}
	P = clarao(P, wp, n);
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	f.a *= nevoa_k;
	ALBEDO = saida(P * real_k * (1.0 - f.a));
	EMISSION = saida(mix(P * (1.0 - real_k), f.rgb, f.a));
	if (dbg > 2.5) { ALBEDO = vec3(0.0); EMISSION = dbg < 3.5 ? vec3(ao) : (dbg < 4.5 ? vec3(ar) : vec3(fb)); }
	ROUGHNESS = 1.0;
}
void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += min(LIGHT_COLOR / PI * ATTENUATION * (0.25 + 0.75 * nl), vec3(1.2));
}
