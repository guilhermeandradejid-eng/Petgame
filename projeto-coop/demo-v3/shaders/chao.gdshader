// Chão com intenção (v3). A cor de vértice não é mais a cor final: são MÁSCARAS com causa, assadas no Blender
// (R = musgo, G = úmido/rego, B = trilha batida, A = ruína/cal), UV1 = (lombada seca, tom lento), UV2 = (oclusão,
// curvatura). Cada material é pintado aqui com o seu desenho: ardósia com grão, rachas e seixos; ESTRATOS e planos
// lascados nas faces íngremes; terra batida com cascalho e borda pisada; musgo em almofada com franja escura;
// pedra molhada com brilho frio pintado; pó de cal na ruína. Transições recortadas por ruído em duas escalas.
// Nada de manchas de "camuflagem": a variação grande é lenta e fraca (±7%); o contraste fica no detalhe.
shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, world_vertex_coords;
#include "res://shaders/comum.gdshaderinc"
#include "res://shaders/tex_cenario.gdshaderinc"
#include "res://shaders/gramado.gdshaderinc"
uniform float real_k = 0.2;
uniform float tom = 1.0;
uniform float esc = 1.0;            // escala do detalhe (1 = plano de jogo; menor = paredes distantes)
uniform float estrato_h = 0.45;     // altura das camadas nas faces íngremes (m)
uniform vec3 pedra = vec3(0.072, 0.074, 0.078);
uniform vec3 pedra_fria = vec3(0.045, 0.054, 0.072);
uniform vec3 terra = vec3(0.070, 0.058, 0.048);
uniform vec3 musgo_a = vec3(0.026, 0.046, 0.028);
uniform vec3 musgo_b = vec3(0.058, 0.094, 0.042);
uniform vec3 cal = vec3(0.118, 0.112, 0.100);
uniform vec3 liquen = vec3(0.20, 0.21, 0.15);
uniform vec3 humus = vec3(0.046, 0.044, 0.030);     // v4: terra escura da mata (no lugar da ardósia)
uniform vec3 luz_dir = vec3(0.35, 1.0, 0.3);
uniform float musgo_k = 1.0;
uniform float nevoa_k = 1.0;
// r2: texturas de detalhe pintadas por código (pedra em triplanar, terra e laje no plano) + normal; cáusticas
uniform sampler2D tex_pedra : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_pedra_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_terra : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_terra_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_laje : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_laje_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_caustica : filter_linear_mipmap, repeat_enable;
uniform float tex_k = 1.0;
uniform float tex_esc = 0.42;       // pedra: repetições por metro (micro); a macro é x 0,27
uniform float terra_esc = 0.9;
uniform float laje_esc = 0.4;
uniform vec4 praca = vec4(0.0);     // v4 (props): xy centro, zw raios da praça de lajes 3D da Ruína (fase/pavimento.gd)
uniform vec4 poca_c = vec4(0.3, 0.2, 4.4, 3.0);
uniform float caustica_k = 0.0;
global uniform float dbg;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = VERTEX; wn = NORMAL; }
vec3 sat(vec3 c, float s) { return mix(vec3(luma(c)), c, s); }
float tri(vec3 p, vec3 n, float s) {
	vec3 w = abs(n); w = pow(w, vec3(3.0)); w /= (w.x + w.y + w.z);
	return vnoise(p.yz * s) * w.x + vnoise(p.xz * s) * w.y + vnoise(p.xy * s) * w.z;
}
// células (seixos, placas rachadas): d1, d2-d1, id
vec3 cel(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float d1 = 8.0, d2 = 8.0; float id = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = vec2(h21(i + g), h21(i + g + 17.3)) * 0.85 + 0.075;
		float d = length(g + o - f);
		if (d < d1) { d2 = d1; d1 = d; id = h21(i + g + 5.1); } else if (d < d2) { d2 = d; }
	}
	return vec3(d1, d2 - d1, id);
}
// v4: célula mais perto (seixos, lascas): distância, id e o vetor do pixel até o centro dela
vec4 cel2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float d1 = 8.0; float id = 0.0; vec2 rel = vec2(0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 r = g + vec2(h21(i + g + 3.1), h21(i + g + 11.7)) * 0.7 + 0.15 - f;
		float d = dot(r, r);
		if (d < d1) { d1 = d; rel = r; id = h21(i + g + 7.7); }
	}
	return vec4(sqrt(d1), id, rel);
}
void fragment() {
	vec3 ns = normalize(wn);
	vec3 nf = normalize(cross(dFdx(wp), dFdy(wp)));
	if (dot(nf, ns) < 0.0) nf = -nf;
	float ingreme = smoothstep(0.82, 0.45, ns.y);
	vec3 n = normalize(mix(ns, nf, 0.25 + 0.6 * ingreme));
	vec3 n0 = n;
	Tri TX; TX.d = vec4(0.5, 1.0, 0.0, 0.5); TX.n = ns;
	if (tex_k > 0.0) {
		TX = tri_cen(tex_pedra, tex_pedra_n, wp, ns, tex_esc * esc, 0.5, 0.7);
		n = normalize(n + (TX.n - ns) * tex_k * 1.1);
	}
	float musgo = COLOR.r * musgo_k, umido = COLOR.g, trilha = COLOR.b, ruina = COLOR.a;
	float lomba = UV.x, tv = 1.0 - UV.y;
	float ao = UV2.x, cv = 1.0 - UV2.y;
	vec3 L = normalize(luz_dir);
	float det = esc;
	// v4: mapa do chão (gramado, secura, detritos, seixos); sem ele (Arena) fica tudo como antes
	bool gm_on = usa_mapa > 0.5;
	vec4 mp = gm_on ? mapa_em(wp.xz) : vec4(0.0);
	// ---------------- pedra (ardósia): tom lento fraco, grão, rachas e seixos
	float lento = vnoise(wp.xz * 0.11) * 0.6 + vnoise(wp.xz * 0.37 + 3.0) * 0.4;
	vec3 P = mix(pedra_fria, pedra, 0.55 + 0.45 * lento) * (0.93 + 0.14 * tv) * tom;
	// (v4: no chão plano o grão lê só o plano xz: 2 ruídos em vez de 6)
	float g = (gm_on && ns.y > 0.95) ? vnoise(wp.xz * 7.0 * det) * 0.55 + vnoise(wp.xz * 19.0 * det) * 0.45
		: tri(wp, n, 7.0 * det) * 0.55 + tri(wp, n, 19.0 * det) * 0.45;
	P *= 0.88 + 0.24 * g;
	P *= mix(1.0, 0.82 + 0.36 * TX.d.r, tex_k);
	// placas rachadas no plano (só pedra seca e plana; v4: não sob o gramado cheio)
	vec2 qp = wp.xz * 0.75 * det + vec2(vnoise(wp.xz * 1.3), vnoise(wp.xz * 1.3 + 9.0)) * 0.6;
	vec3 c1 = (gm_on && mp.r > 0.6 && ruina < 0.05) ? vec3(1.0, 1.0, 0.5) : cel(qp);
	float plano = 1.0 - ingreme;
	float racha = (1.0 - tex_k * 0.7) * smoothstep(0.026, 0.008, c1.y) * smoothstep(0.55, 0.72, vnoise(wp.xz * 0.6 + 4.0) * 0.7 + vnoise(wp.xz * 2.1) * 0.3) * plano;
	P *= 0.96 + 0.08 * c1.z * plano;
	float lip = smoothstep(0.07, 0.035, c1.y) * (1.0 - smoothstep(0.035, 0.01, c1.y)) * plano * smoothstep(0.55, 0.72, vnoise(wp.xz * 0.6 + 4.0) * 0.7 + vnoise(wp.xz * 2.1) * 0.3);
	// ---------------- estratos e planos lascados nas faces íngremes
	float ey = wp.y / estrato_h + vnoise(wp.xz * 0.35) * 1.4 + vnoise(wp.xz * 1.7) * 0.25;
	float fb = fract(ey);
	float kb = h21(vec2(floor(ey), 3.0));
	vec3 EST = P * (0.86 + 0.28 * kb);
	float d = dot(n, L);
	float v = smoothstep(-0.3, 0.95, d);
	v = mix(v, floor(v * 4.0 + 0.5) / 4.0, 0.5);
	EST *= mix(vec3(0.5, 0.55, 0.68), vec3(1.2, 1.26, 1.34), v);
	EST = mix(EST, EST * 0.35, smoothstep(0.08, 0.0, fb) * 0.9);            // junta
	EST = mix(EST, sat(EST, 0.8) * 1.3, smoothstep(0.86, 0.97, fb) * 0.45);  // lábio
	float escorre = smoothstep(0.58, 0.82, vnoise(vec2((wp.x + wp.z) * 1.7 * det, wp.y * 0.18)));
	EST *= 1.0 - escorre * 0.35;
	P = mix(P, EST, ingreme);
	// ---------------- lombada seca: mais clara, com líquen pálido
	float lq = smoothstep(0.7, 0.75, vnoise(wp.xz * 4.3 * det)) * lomba;
	P = mix(P, sat(P, 0.8) * 1.18, lomba * 0.45);
	P = mix(P, liquen * (0.85 + 0.3 * g), lq * 0.5 * plano);
	// ---------------- ruína: pó de cal sobre a pedra
	float calk = smoothstep(0.25, 0.65, ruina + (vnoise(wp.xz * 2.5) - 0.5) * 0.5);
	P = mix(P, cal * (0.85 + 0.25 * g), calk * 0.55);
	// ---------------- v4: HÚMUS. Na mata, na volta e na poça o chão andável é terra escura esverdeada (a máscara
	// de musgo de vértice, por área); a ardósia fica nas cristas, lombadas e na ruína
	if (gm_on) {
		float hu = smoothstep(0.24, 0.5, musgo + (vnoise(wp.xz * 0.9) - 0.5) * 0.2) * (1.0 - lomba * 0.8) * (1.0 - ingreme) * (1.0 - calk);
		if (hu > 0.0) {
			vec4 dH = texture(tex_terra, rot2(wp.xz, 0.7) * 0.5);
			vec3 H = humus * (0.72 + 0.55 * dH.r) * (0.9 + 0.2 * lento);
			H = mix(H, H * 0.45, (1.0 - dH.g) * 0.6);
			H = mix(H, pedra * (0.8 + 0.5 * dH.r), dH.b * 0.5);
			P = mix(P, H, hu * 0.88);
		}
	}
	// ---------------- molhado: escuro, frio e com brilho pintado (a luz fria de cima no espelho d'água)
	float wm = smoothstep(0.2, 0.55, umido + (vnoise(wp.xz * 3.0 * det) - 0.5) * 0.35);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 R = reflect(-V, ns);
	float brilho = smoothstep(0.88, 0.97, dot(R, L)) + smoothstep(0.55, 0.85, R.y) * 0.25;
	vec3 Wc = P * vec3(0.52, 0.58, 0.68);
	Wc += vec3(0.05, 0.065, 0.085) * brilho * smoothstep(0.4, 0.7, vnoise(wp.xz * 1.6 + 2.0));
	P = mix(P, Wc, wm * 0.85);
	// ---------------- trilha batida: terra com cascalho, borda pisada mais escura
	float tm = smoothstep(0.32, 0.55, trilha + (vnoise(wp.xz * 4.0) - 0.5) * 0.28 + (vnoise(wp.xz * 13.0) - 0.5) * 0.12);
	// (v4: as 3 leituras de tex_terra só onde há trilha ou a borda dela)
	if (!gm_on || trilha > 0.1) {
	// r2: terra batida com seixos de verdade (textura: seixos com volume e sombra, pedriscos, raízes, barro rachado)
	vec2 tuv = wp.xz * terra_esc * det;
	vec4 dT = texture(tex_terra, tuv);
	vec4 dT2 = texture(tex_terra, rot2(wp.xz, 1.9) * terra_esc * det * 0.31 + 0.3);
	vec2 tnT = texture(tex_terra_n, tuv).xy * 2.0 - 1.0;
	vec3 nT = normalize(vec3(tnT.x, 1.0, -tnT.y) * vec3(1.3, 1.0, 1.3));
	float relT = dot(nT, L) - L.y;
	vec3 T = terra * (0.78 + 0.45 * mix(dT.r, dT2.r, 0.35)) * (0.95 + 0.1 * tv);
	float seixo = max(dT.b, dT2.b * 0.8);
	vec3 pedrisco = mix(pedra * 1.15, pedra_fria * 1.4, step(0.5, fract(dT.r * 7.0))) * (0.7 + 0.8 * dT.r);
	T = mix(T, pedrisco, seixo * 0.9);
	T *= 1.0 + relT * 1.6;
	T = mix(T, T * vec3(0.35, 0.36, 0.42), (1.0 - dT.g) * 0.85);
	// pegadas: botas da guilda batendo a trilha (pares ovais rasos, no sentido da trilha)
	vec2 pg = wp.xz * 1.6;
	vec2 pgi = floor(pg); vec2 pgf = fract(pg) - 0.5;
	float pe = smoothstep(0.32, 0.22, length(pgf * vec2(1.0, 0.62) + (vec2(h21(pgi), h21(pgi + 4.0)) - 0.5) * 0.3)) * step(0.62, h21(pgi + 9.0));
	T = mix(T, T * 0.72, pe * 0.55);
	if (gm_on) {
		// v4: lama nas concavidades da trilha: mais escura, com o brilho frio de cima
		float lama = smoothstep(-0.05, -0.45, cv) * smoothstep(0.45, 0.65, vnoise(wp.xz * 1.4 + 7.0));
		T = mix(T, T * vec3(0.5, 0.52, 0.58), lama * 0.7);
		T += vec3(0.035, 0.045, 0.06) * brilho * lama;
	}
	float bordaT = smoothstep(0.12, 0.32, trilha) * (1.0 - tm);
	P = mix(P, P * 0.72, bordaT * 0.6);
	P = mix(P, T, tm);
	}
	// ---------------- r2: lajes antigas com rejunte sob o pó de cal da ruína
	// v4 (props): na praça de Thessimor as lajes são peças 3D; aqui embaixo só se vê o que aparece pelas juntas e
	// pelos buracos: terra escura e úmida com limo (a junta lê como sulco fundo). Fora da praça, as lajes pintadas.
	float pk = 0.0;
	if (praca.z > 0.0) {
		float kpr = length((wp.xz - praca.xy) / praca.zw) + (vnoise(wp.xz * 0.9) - 0.5) * 0.2;
		pk = 1.0 - smoothstep(0.86, 1.04, kpr);
	}
	if (tex_k > 0.0 && ruina > 0.05) {
		vec2 luv = rot2(wp.xz, 0.14) * laje_esc;
		vec4 dL = texture(tex_laje, luv);
		vec2 tnL = texture(tex_laje_n, luv).xy * 2.0 - 1.0;
		vec3 nL = normalize(vec3(tnL.x, 1.0, -tnL.y) * vec3(1.2, 1.0, 1.2));
		vec3 LJ = cal * 0.75 * (0.7 + 0.6 * dL.r);
		LJ *= 1.0 + (dot(nL, L) - L.y) * 1.4;
		LJ = mix(LJ, LJ * vec3(0.3, 0.32, 0.38), (1.0 - dL.g) * 0.9);
		LJ = mix(LJ, musgo_a * 1.2, dL.b * smoothstep(0.3, 0.7, vnoise(wp.xz * 3.0)) * 0.7);
		P = mix(P, LJ, smoothstep(0.2, 0.6, ruina) * 0.85 * (1.0 - pk));
	}
	if (pk > 0.0) {
		vec3 J = mix(terra * 0.72, musgo_a * 1.15, smoothstep(0.35, 0.7, vnoise(wp.xz * 2.3)) * 0.7);
		J *= 0.7 + 0.55 * vnoise(wp.xz * 11.0);
		P = mix(P, J, pk * 0.85);
	}
	float m = 0.0;
	if (gm_on) {
		// ---------------- v4: LEITO DO GRAMADO. O chão embaixo da grama 3D, na mesma forma (R do mapa) e na cor da
		// raiz das lâminas; borda nítida e orgânica, franja escura de contato por fora; riscos de lâmina pintados
		// (alongados para o fundo da tela) e a onda clara do vento passando pelo leito junto com as lâminas.
		float gm = mp.r + (vnoise(wp.xz * 1.1) - 0.5) * 0.2 + (vnoise(wp.xz * 3.7) - 0.5) * 0.08;
		float aw = fwidth(gm) + 0.01;
		m = smoothstep(0.40 - aw, 0.40 + aw, gm);
		float franja = smoothstep(0.28, 0.40, gm) * (1.0 - m);
		P = mix(P, P * vec3(0.6, 0.66, 0.66), franja * 0.6);
		if (m > 0.0) {
			vec3 LC = cor_leito(mp.g, wp.xz) * (0.85 + 0.3 * vnoise(wp.xz * 0.7));
			float risco = vnoise(vec2(wp.x * 26.0, wp.z * 8.0 + vnoise(wp.xz * 2.5) * 2.0));
			LC *= 0.86 + 0.32 * smoothstep(0.4, 0.9, risco) * smoothstep(0.4, 0.7, gm);
			LC *= 1.0 + 0.35 * vento_campo(wp.xz).z;
			LC = mix(LC, LC * vec3(0.75, 0.85, 0.95), wm * 0.4);
			P = mix(P, LC, m);
		}
		// ---------------- v4: SEIXOS (canal A): na borda da trilha, na franja dos gramados e junto às colunas.
		// Disco de 7 a 11 cm, topo claro do lado da luz, anel de contato escuro; frio ou quente pelo id
		if (mp.a > 0.02) {
			vec4 c2 = cel2(wp.xz * 3.0);
			float on = step(c2.y, mp.a * 0.5 * smoothstep(0.3, 0.6, vnoise(wp.xz * 0.8 + 2.0) + mp.a * 0.4)) * (1.0 - m * 0.7);
			vec2 q = rot2(c2.zw, c2.y * 31.0) * vec2(1.0, 1.25 + 0.6 * fract(c2.y * 3.3));
			float sd = length(q) - (0.12 + 0.2 * fract(c2.y * 13.7)) + (vnoise(wp.xz * 22.0) - 0.5) * 0.09;
			float corpo = (1.0 - smoothstep(-0.025, 0.015, sd)) * on;
			float anel = smoothstep(0.07, 0.0, sd) * (1.0 - corpo) * on;
			float lado = clamp(dot(-c2.zw, normalize(L.xz)) * 3.0 + 0.4, 0.0, 1.0);
			vec3 SX = mix(pedra_fria * 1.2, pedra * vec3(1.18, 1.1, 1.0), step(0.5, fract(c2.y * 5.1)));
			SX *= 0.7 + 0.45 * lado;
			P = mix(P, P * 0.55, anel * 0.6);
			P = mix(P, SX, corpo * 0.9);
		}
		// ---------------- v4: DETRITOS (canal B): lascas de chapéu de cogumelo (teal e violeta) perto dos fungos;
		// no ninho seco, gravetos e lascas de osso
		if (mp.b > 0.02) {
			vec4 c3 = cel2(wp.xz * 2.2 + 17.0);
			float on = step(c3.y, mp.b * 0.7) * (1.0 - m);
			float seco = step(0.5, mp.g);
			float grav = seco * step(0.45, fract(c3.y * 7.3));
			vec2 ab = mix(vec2(0.2, 0.09), vec2(0.34, 0.05), grav);
			vec2 q = rot2(c3.zw, c3.y * 40.0);
			float e = length(q / ab);
			float corpo = (1.0 - smoothstep(0.85, 1.0, e)) * on;
			vec3 lasca = mix(vec3(0.035, 0.11, 0.11), vec3(0.075, 0.055, 0.13), step(0.5, fract(c3.y * 3.7)));
			vec3 DC = mix(lasca, mix(vec3(0.15, 0.14, 0.12), vec3(0.06, 0.045, 0.03), grav), seco);
			DC *= 0.75 + 0.5 * smoothstep(-1.0, 1.0, q.y / ab.y);
			P = mix(P, P * 0.5, smoothstep(1.35, 1.0, e) * (1.0 - corpo) * on * 0.6);
			P = mix(P, DC, corpo);
		}
	} else {
	// ---------------- musgo em almofada: borda recortada, miolo mais claro em tufos, franja escura por fora
	float br = (vnoise(wp.xz * 2.2 * det) - 0.5) * 0.45 + (vnoise(wp.xz * 8.0 * det) - 0.5) * 0.22;
	float mm = musgo + br - tm * 0.6;
	float aw = fwidth(mm) + 0.008;
	m = smoothstep(0.45 - aw, 0.45 + aw, mm);
	float franja = smoothstep(0.32, 0.45, mm) * (1.0 - m);
	P = mix(P, P * 0.55 * vec3(0.9, 0.95, 1.0), franja * 0.6);
	float tufo = vnoise(wp.xz * 11.0 * det) * 0.6 + vnoise(wp.xz * 27.0 * det) * 0.4;
	float dentro = smoothstep(0.45, 0.8, mm);
	vec3 MC = mix(musgo_a, musgo_b, smoothstep(0.3, 0.75, tufo) * (0.5 + 0.5 * dentro));
	MC = mix(MC, musgo_b * 1.6 + vec3(0.008, 0.012, 0.0), smoothstep(0.8, 0.92, tufo) * 0.4);
	MC = mix(MC, MC * vec3(0.7, 0.8, 0.9), wm * 0.4);
	P = mix(P, MC, m);
	}
	// ---------------- luz: zenital + faceta, oclusão fria, curvatura (convexo gasto claro, côncavo escuro)
	P *= 0.82 + 0.26 * smoothstep(0.1, 0.95, n.y) * (1.0 - ingreme * 0.5);
	float w = 1.0 - smoothstep(0.45, 0.95, ao);
	P = mix(P, P * vec3(0.38, 0.42, 0.52), w * 0.7);
	P *= 1.0 + clamp(cv, -1.0, 1.0) * 0.12;
	P = mix(P, P * 0.5, racha * (1.0 - m) * (1.0 - tm) * 0.7);
	P = mix(P, sat(P, 0.8) * 1.22, lip * (1.0 - m) * (1.0 - tm) * 0.3);
	// r2: cavidade e lascas da pedra (fora da terra e do musgo), quinas gastas claras
	float lv = (1.0 - m) * (1.0 - tm);
	if (gm_on) lv *= mix(0.25, 1.0, ingreme);     // v4: sem as 'veias' (estratos da textura) no chão plano
	P = mix(P, P * vec3(0.32, 0.35, 0.44), (1.0 - TX.d.g) * 0.6 * tex_k * lv);
	P = mix(P, sat(P, 0.75) * 1.35 + 0.006, TX.d.b * 0.35 * tex_k * lv);
	P *= 1.0 + (dot(n, L) - dot(n0, L)) * 1.1 * tex_k * (1.0 - tm) * (gm_on ? mix(0.35, 1.0, ingreme) * (1.0 - m * 0.7) : 1.0);
	P = pocas(P, wp, 1.0);
	P = pocas_frias(P, wp);
	if (caustica_k > 0.0) {
		// cáusticas: a água da poça joga uma rede de luz fria na beira molhada
		float rp = length((wp.xz - poca_c.xy) / poca_c.zw);
		float perto = smoothstep(1.45, 0.98, rp) * step(0.8, rp);
		if (perto > 0.0) {
			float c1 = texture(tex_caustica, wp.xz * 0.55 + vec2(0.03, 0.02) * vento.w).r;
			float c2 = texture(tex_caustica, rot2(wp.xz, 1.3) * 0.42 - vec2(0.025, 0.035) * vento.w + 0.5).r;
			P += vec3(0.22, 0.4, 0.44) * pow(min(c1, c2) * 1.6, 2.0) * perto * 0.07 * caustica_k;
		}
	}
	P = clarao(P, wp, n);
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	f.a *= nevoa_k;
	ALBEDO = saida(P * real_k * (1.0 - f.a));
	EMISSION = saida(mix(P * (1.0 - real_k), f.rgb, f.a));
	if (dbg > 2.5) { ALBEDO = vec3(0.0); EMISSION = dbg < 3.5 ? COLOR.rgb : (dbg < 4.5 ? vec3(ao) : (dbg < 5.25 ? vec3(cv * 0.5 + 0.5) : mp.rgb)); }
	ROUGHNESS = 1.0;
}
void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += min(LIGHT_COLOR / PI * ATTENUATION * (0.3 + 0.7 * nl), vec3(1.2));
}
