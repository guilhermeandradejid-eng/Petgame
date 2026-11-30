// v4 (cenário orgânico): galhos, raízes, ossos, crânios, cepo, caixotes, barris e vime procedurais (fase/organico.gd).
// Um material para a peça inteira (1 chamada): COLOR.a escolhe a matéria — CASCA (> 0,85: textura cen_casca com
// sulcos, placas e líquen), MADEIRA serrada (0,6 a 0,85: cen_madeira, veio ao longo de v; UV.y > 40 = topo com
// anéis), METAL pintado (0,35 a 0,6: degradê céu-chão em faixas, como o mini) e TINTA chapada (< 0,35: osso, corda,
// pano, palha). UV em metros (u em volta, v ao longo); UV2.x = oclusão (o pé que toca o chão já sai escuro do
// gerador), UV2.y = aresta (quina viva clara). Luz pintada como o resto do mundo: chave fria de cima, lavagem nos
// vãos, poças quentes das lanternas e frias dos cogumelos; a luz real do motor soma até ±20%.
shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform sampler2D tex_casca : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_casca_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_madeira : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_madeira_n : filter_linear_mipmap, repeat_enable;
uniform float real_k = 0.2;
uniform float tom = 1.0;
uniform vec2 esc_casca = vec2(1.3, 0.42);     // repetições por metro (u em volta, v ao longo)
uniform vec2 esc_madeira = vec2(1.6, 0.45);
uniform vec3 luz_dir = vec3(0.35, 1.0, 0.3);
uniform vec3 liquen = vec3(0.24, 0.26, 0.19);
uniform vec3 musgo_a = vec3(0.030, 0.052, 0.030);
uniform vec3 musgo_b = vec3(0.062, 0.100, 0.045);
uniform float musgo_k = 0.0;        // musgo em almofada nas faces de cima (troncos caídos, raízes)
uniform float nevoa_k = 1.0;
uniform float oclui = 0.0;          // abre o furo pontilhado na frente do herói (peças altas)
global uniform vec4 oclusao;
global uniform float dbg;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
vec3 sat(vec3 c, float s) { return mix(vec3(luma(c)), c, s); }
void fragment() {
	if (oclui > 0.0 && oclusao.w > 0.0) {
		vec3 camp = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		vec3 alvo = oclusao.xyz + vec3(0.0, 0.7, 0.0);
		vec3 dd = alvo - camp;
		float L = length(dd);
		dd /= L;
		float tt = dot(wp - camp, dd);
		float rr = length((wp - camp) - dd * tt);
		if (tt > 0.0 && tt < L - 0.7 && wp.y > oclusao.y + 0.35) {
			float kk = 1.0 - smoothstep(1.1, 2.4, rr);
			float bb = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
			if (bb < kk * 0.82) {
				discard;
			}
		}
	}
	vec3 N = normalize(wn);
	float a = COLOR.a;
	float k_casca = step(0.85, a);
	float k_mad = step(0.6, a) * (1.0 - k_casca);
	float k_metal = step(0.35, a) * (1.0 - step(0.6, a));
	float k_tex = k_casca + k_mad;
	bool topo = UV.y > 40.0;
	vec2 uvc = UV * esc_casca;
	vec2 uvm = UV * esc_madeira;
	// as duas texturas são lidas sempre (sem desvio por pixel: as derivadas ficam válidas)
	vec4 dc = texture(tex_casca, uvc);
	vec4 dm = texture(tex_madeira, uvm);
	vec2 nc = texture(tex_casca_n, uvc).xy * 2.0 - 1.0;
	vec2 nm = texture(tex_madeira_n, uvm).xy * 2.0 - 1.0;
	vec4 d = mix(dm, dc, k_casca);
	vec2 tn = mix(nm, nc, k_casca);
	vec2 uv = mix(uvm, uvc, k_casca);
	if (topo) { d = vec4(0.5, 1.0, 0.0, 0.5); tn = vec2(0.0); }
	// referencial de tangente pelas derivadas (cotangente), como no shader madeira
	vec3 dp1 = dFdx(wp), dp2 = dFdy(wp);
	vec2 du1 = dFdx(uv), du2 = dFdy(uv);
	vec3 p2 = cross(dp2, N), p1 = cross(N, dp1);
	vec3 T = p2 * du1.x + p1 * du2.x;
	vec3 B = p2 * du1.y + p1 * du2.y;
	float im = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-12));
	vec3 n = normalize(N + (T * im * tn.x - B * im * tn.y) * 0.9 * k_tex);
	vec3 base = vc(COLOR.rgb) * tom;
	vec3 L = normalize(luz_dir);
	float ao = UV2.x;
	float ar = UV2.y;
	float up = smoothstep(0.1, 0.8, n.y);
	vec3 P = base;
	// casca: placas claras, sulcos fundos e frios, líquen pálido nas placas de cima
	vec3 Pc = base * (0.42 + 1.15 * d.r);
	Pc = mix(Pc, Pc * vec3(0.3, 0.31, 0.4), (1.0 - d.g) * 0.85);
	Pc = mix(Pc, liquen * (0.75 + 0.5 * d.r), d.b * (0.25 + 0.5 * up) * 0.8);
	// madeira serrada: veio, nós e rachas; o topo cortado mostra os anéis
	vec3 Pm = base * (0.5 + 1.0 * d.r);
	Pm = mix(Pm, Pm * vec3(0.55, 0.5, 0.48), d.b * 0.7);
	Pm = mix(Pm, Pm * vec3(0.35, 0.36, 0.45), (1.0 - d.g) * 0.7);
	if (topo) {
		float r = length(UV - vec2(50.0));
		float an = 0.5 + 0.5 * sin(r * 120.0 + vnoise(UV * 6.0) * 3.0);
		Pm = base * (0.85 + 0.22 * an) * vec3(1.1, 1.0, 0.9);
		Pm = mix(Pm, Pm * 0.45, smoothstep(0.03, 0.0, abs(fract(atan(UV.y - 50.0, UV.x - 50.0) * 1.3) - 0.5)) * 0.35);
		Pc = Pm;
	}
	// tinta (osso, palha, pano): cor chapada com pincelada fosca
	vec3 Pt = base * (0.93 + 0.14 * vnoise(wp.xz * 9.0 + wp.y * 5.0));
	P = Pc * k_casca + Pm * k_mad + Pt * (1.0 - k_tex);
	// luz pintada: chave fria de cima + relevo do normal; ventre escuro e frio
	float k = dot(n, L);
	float v = smoothstep(-0.4, 0.95, k);
	P *= mix(vec3(0.4, 0.43, 0.54), vec3(1.15, 1.12, 1.08), v);
	P *= 1.0 + (dot(n, L) - dot(N, L)) * 1.2 * k_tex;
	// metal pintado como metal (sem reflexo real): degradê de céu e chão pelo reflexo, em faixas
	if (k_metal > 0.5) {
		vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
		vec3 r = reflect(-V, N);
		float t = r.y;
		float b = t > 0.55 ? 1.55 : (t > 0.15 ? 1.05 : (t > -0.25 ? 0.42 : 0.75));
		P = sat(base, 0.8) * b;
		P = mix(P, vec3(0.95, 0.93, 0.88), smoothstep(0.86, 0.93, t) * 0.7);
	}
	// lavagem nos vãos (oclusão assada) e a quina viva clara
	float w = 1.0 - smoothstep(0.45, 0.98, ao);
	P = mix(P, P * vec3(0.3, 0.32, 0.42), w * 0.85);
	P = mix(P, sat(P, 0.8) * 1.4 + 0.012, ar * (0.35 + 0.4 * up) * (1.0 - k_metal * 0.5));
	// musgo em almofada no lado de cima (troncos e raízes do chão úmido)
	if (musgo_k > 0.0) {
		float br = vnoise(wp.xz * 3.1 + wp.y * 2.0) * 0.6 + vnoise(wp.xz * 9.0) * 0.4;
		float mm = smoothstep(0.35, 0.9, N.y) * 0.9 + (br - 0.5) * 0.9 + (1.0 - d.g) * 0.15 - 0.42;
		float aw = fwidth(mm) + 0.01;
		float mk = smoothstep(-aw, aw, mm) * musgo_k * k_tex;
		vec3 MC = mix(musgo_a, musgo_b, smoothstep(0.3, 0.7, vnoise(wp.xz * 14.0))) * (0.75 + 0.45 * v);
		P = mix(P, P * 0.55, smoothstep(-0.12, 0.0, mm) * (1.0 - mk) * musgo_k * 0.6 * k_tex);
		P = mix(P, MC, mk);
	}
	P = pocas(P, wp, 1.0);
	P = pocas_frias(P, wp);
	P = clarao(P, wp, n);
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	f.a *= nevoa_k;
	ALBEDO = saida(P * real_k * (1.0 - f.a));
	EMISSION = saida(mix(P * (1.0 - real_k), f.rgb, f.a));
	if (dbg > 0.5 && dbg < 2.5) { ALBEDO = vec3(0.0); EMISSION = dbg < 1.5 ? vec3(ao) : vec3(ar, k_casca, k_metal); }
	ROUGHNESS = 1.0;
}
void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += min(LIGHT_COLOR / PI * ATTENUATION * (0.3 + 0.7 * nl), vec3(1.2));
}
