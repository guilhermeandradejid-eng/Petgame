// Comum a todos os materiais de Plumbdeep. A atmosfera é feita no material (igual no Compatibility e no Forward+):
// perspectiva atmosférica por passos de 250 m (valor 30% mais perto da névoa, saturação -40%) e névoa de altura
// que só existe abaixo do plano de jogo. O Forward+ soma névoa volumétrica por cima.
global uniform vec4 nevoa_cor;      // rgb: cor da névoa fria; a: força geral
global uniform vec4 nevoa_par;      // x: início (m), y: passo (m), z: valor por passo, w: saturação por passo
global uniform vec4 nevoa_alt;      // x: topo da névoa de altura (y), y: densidade por metro, z: brilho extra, w: altura de fade
global uniform vec4 nevoa_alt_cor;  // rgb: cor da névoa de altura
global uniform vec4 vento;          // xy: direção, z: força, w: tempo
global uniform vec4 resp;           // x: respiração (-1 inspira, 0 prende, 1 expira), y: raio da frente (m), zw: origem xz da frente
global uniform vec4 flash;          // xyz: posição do clarão da reação, w: força (luz pintada barata)
global uniform vec4 flash_cor;
// v2: poças de luz quente PINTADAS (vela, geodo, isca, postes, guincho): xyz posição, w raio. Iguais nos dois
// renderers e baratas no iPhone; no PC as OmniLight somam por cima.
global uniform vec4 lq0; global uniform vec4 lq1; global uniform vec4 lq2; global uniform vec4 lq3; global uniform vec4 lq4;
global uniform vec4 lq5; global uniform vec4 lq6; global uniform vec4 lq7; global uniform vec4 lq8; global uniform vec4 lq9;

float h31(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float h21(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
float vnoise3(vec3 p) {
	vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(h31(i), h31(i + vec3(1,0,0)), f.x), mix(h31(i + vec3(0,1,0)), h31(i + vec3(1,1,0)), f.x), f.y);
	float b = mix(mix(h31(i + vec3(0,0,1)), h31(i + vec3(1,0,1)), f.x), mix(h31(i + vec3(0,1,1)), h31(i + vec3(1,1,1)), f.x), f.y);
	return mix(a, b, f.z);
}
// O Compatibility (WebGL2) escreve a cor final sem a conversão linear -> sRGB que o Forward+ faz no fim; 'saida'
// aplica essa conversão só no Compatibility, para os dois renderers darem os mesmos pixels. 'vc' fica como
// ponto único de leitura da cor de vértice (linear nos dois).
vec3 vc(vec3 c) { return c; }
vec3 saida(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	c = max(c, vec3(0.0));
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
#else
	return c;
#endif
}
float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

// quanto da névoa cobre este ponto (0..1) e a cor dela
vec4 atmos_k(vec3 wp, vec3 cam) {
	float d = max(length(wp - cam) - nevoa_par.x, 0.0);
	float n = d / nevoa_par.y;
	float kv = 1.0 - pow(1.0 - nevoa_par.z, n);
	// névoa de altura: comprimento do raio dentro da camada abaixo do topo
	float top = nevoa_alt.x;
	float L = length(wp - cam);
	float inside = 0.0;
	if (wp.y < top) {
		float dy = max(cam.y - wp.y, 0.01);
		inside = L * clamp((top - wp.y) / dy, 0.0, 1.0);
	}
	float kh = 1.0 - exp(-inside * nevoa_alt.y);
	kh *= smoothstep(0.0, nevoa_alt.w, top - wp.y);
	vec3 col = mix(nevoa_cor.rgb, nevoa_alt_cor.rgb, clamp(kh / max(kv + kh, 0.001), 0.0, 1.0));
	float k = 1.0 - (1.0 - kv) * (1.0 - kh);
	return vec4(col, clamp(k * nevoa_cor.a, 0.0, 0.985));
}
vec3 atmos(vec3 c, vec3 wp, vec3 cam) {
	float d = max(length(wp - cam) - nevoa_par.x, 0.0);
	float ks = 1.0 - pow(1.0 - nevoa_par.w, d / nevoa_par.y);
	c = mix(c, vec3(luma(c)), ks * nevoa_cor.a);
	vec4 f = atmos_k(wp, cam);
	return mix(c, f.rgb, f.a);
}
// v3 (efeitos): LUZ DE EFEITO PINTADA. 4 luzes de efeito (fxl0..fxl3: xyz posição, w raio; fxc0..fxc3: rgb cor x
// energia) somadas em todo material que chama clarao() (terreno, heróis, inimigos, fungos, tufos, água). Queda em 3
// degraus suaves (a mesma mão das poças quentes) e lambert recortado: a Corrente acende a caverna em azul também no
// iPhone. No PC as OmniLight3D de efeito somam por cima (fx.gd liga as duas coisas com uma chamada só).
global uniform vec4 fxl0; global uniform vec4 fxl1; global uniform vec4 fxl2; global uniform vec4 fxl3;
global uniform vec4 fxc0; global uniform vec4 fxc1; global uniform vec4 fxc2; global uniform vec4 fxc3;
vec3 luz_fx1(vec3 wp, vec3 n, vec4 L, vec4 C) {
	if (L.w <= 0.0) return vec3(0.0);
	vec3 d = L.xyz - wp;
	float r = length(d);
	float x = clamp(1.0 - r / L.w, 0.0, 1.0);
	float k = smoothstep(0.0, 0.1, x) * 0.3 + smoothstep(0.32, 0.42, x) * 0.3 + smoothstep(0.62, 0.72, x) * 0.4;
	k *= 0.55 + 0.45 * x;
	float lam = 0.3 + 0.7 * smoothstep(-0.15, 0.35, dot(n, d / max(r, 0.001)));
	return C.rgb * k * lam;
}
vec3 luz_fx(vec3 wp, vec3 n) {
	return luz_fx1(wp, n, fxl0, fxc0) + luz_fx1(wp, n, fxl1, fxc1) + luz_fx1(wp, n, fxl2, fxc2) + luz_fx1(wp, n, fxl3, fxc3);
}
// clarão barato de reação (luz pintada que o iPhone também tem) + as 4 luzes de efeito
vec3 clarao(vec3 c, vec3 wp, vec3 n) {
	vec3 L = luz_fx(wp, n);
	L = L / (1.0 + 0.22 * luma(L));       // comprime: o pico acende sem estourar o branco
	c = c + c * L + L * 0.03;
	if (flash.w <= 0.0) return c;
	vec3 d = flash.xyz - wp;
	float r = length(d);
	float k = flash.w * clamp(1.0 - r / 7.0, 0.0, 1.0);
	k *= k * (0.5 + 0.5 * clamp(dot(n, d / max(r, 0.001)), 0.0, 1.0));
	return c + c * flash_cor.rgb * k * 0.35 + flash_cor.rgb * k * 0.06;
}

// poça de luz em 3 degraus de pincel (sem degradê contínuo): borda larga fraca, miolo mais forte
float poca_k(vec4 L, vec3 wp) {
	if (L.w <= 0.0) return 0.0;
	float d = length((wp - L.xyz) * vec3(1.0, 1.6, 1.0)) / L.w;
	return smoothstep(1.0, 0.92, d) * 0.45 + smoothstep(0.62, 0.55, d) * 0.35 + smoothstep(0.3, 0.24, d) * 0.2;
}
vec3 pocas(vec3 c, vec3 wp, float k) {
	float s = poca_k(lq0, wp) + poca_k(lq1, wp) + poca_k(lq2, wp) + poca_k(lq3, wp) + poca_k(lq4, wp)
		+ poca_k(lq5, wp) + poca_k(lq6, wp) + poca_k(lq7, wp) + poca_k(lq8, wp) + poca_k(lq9, wp);
	s = min(s, 1.2) * k;
	vec3 q = vec3(1.0, 0.64, 0.3);
	// r1: fora das poças de luz o mundo cai ~28% (escuridão de verdade); dentro, a luz quente manda
	float fora = mix(0.72, 1.0, clamp(s * 1.4, 0.0, 1.0));
	return c * fora * (1.0 + q * s * 1.1) + q * s * 0.02;
}

// cores 'source_color' de uniformes: no Compatibility chegam em sRGB; lineariza aqui (no Forward+ já são lineares)
vec3 entrada(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
#else
	return c;
#endif
}

// v3 (integração): CENÁRIO QUE REAGE. Um choque global por vez (o golpe mais recente): fungos, musgo e grama
// achatam, balançam e voltam com mola; a frente do choque corre pelo chão a ~9 m/s. Os passos dos heróis
// (xz das poças de luz das lanternas lq0..lq3) afastam a grama na passagem.
global uniform vec4 choque;     // xyz: centro do golpe, w: força (0..1)
global uniform vec4 choque_b;   // x: segundos desde o golpe, y: raio (m)
vec3 desloc_choque(vec3 o, float hh, float alt) {
	vec3 d = vec3(0.0);
	if (choque.w > 0.0) {
		vec2 rel = o.xz - choque.xz;
		float r = length(rel);
		float tl = choque_b.x - r / 9.0;
		if (tl > 0.0) {
			float fall = smoothstep(choque_b.y, 0.0, r);
			float osc = exp(-tl * 4.5) * cos(tl * 24.0);
			vec2 away = rel / max(r, 0.05);
			d.xz += away * choque.w * fall * osc * 0.45 * alt * hh * hh;
			d.y -= choque.w * fall * osc * 0.32 * alt * hh;
		}
	}
	return d;
}
vec2 desloc_passos(vec3 o, float hh) {
	vec2 d = vec2(0.0);
	for (int i = 0; i < 4; i++) {
		vec4 L = i == 0 ? lq0 : (i == 1 ? lq1 : (i == 2 ? lq2 : lq3));
		if (L.w <= 0.0) continue;
		vec2 rel = o.xz - L.xz;
		float r = length(rel);
		d += rel / max(r, 0.02) * smoothstep(0.45, 0.1, r) * 0.12 * hh;
	}
	return d;
}

// ---------------------------------------------------------------------------------------------------------------
// Rodada 2 (cenário): VENTO COM RAJADAS e a RESPIRAÇÃO DO ABISMO. Um campo de vento só, lido pela grama, flora,
// musgo, fios pendentes, esporos e névoa: brisa de base, ondas de rajada que correm pelo chão na direção do vento
// (a grama clareia na crista, como em anime) e a 'respiração' periódica do abismo (rajada.x de 0 a 1 a cada ~10 s).
global uniform vec4 rajada;     // x: força da respiração (0..1), y: segundos desde o início dela, zw: direção xz
// x: deslocamento (m por m de altura) no plano xz, devolvido em .xy; .z = crista da onda (0..1) para o brilho
vec3 vento_campo(vec2 p) {
	float t = vento.w;
	vec2 dir = normalize(vento.xy + vec2(1e-4));
	float onda = 0.5 + 0.5 * sin(dot(p, dir) * 0.55 - t * 1.7 + vnoise(p * 0.15) * 2.0);
	onda = onda * onda * onda;
	float nz = vnoise(p * 0.35 - dir * t * 0.9);
	float base = vento.z * (0.3 + 0.2 * sin(t * 1.3 + dot(p, vec2(0.71, 1.37))));
	float raj = rajada.x * (0.55 + 0.9 * vnoise(p * 0.25 + rajada.zw * t * 1.2));
	vec2 d = dir * (base + onda * (0.35 + 0.65 * nz) * vento.z * 1.6) + rajada.zw * raj * 1.3;
	return vec3(d, clamp(onda * nz * 1.6 + raj * 0.6, 0.0, 1.0));
}
// poças FRIAS pintadas da bioluminescência (colônias de cogumelos): xyz posição, w raio; lb_cor rgb = cor
global uniform vec4 lb0; global uniform vec4 lb1; global uniform vec4 lb2; global uniform vec4 lb3;
global uniform vec4 lb_cor;
vec3 pocas_frias(vec3 c, vec3 wp) {
	float s = poca_k(lb0, wp) + poca_k(lb1, wp) + poca_k(lb2, wp) + poca_k(lb3, wp);
	s = min(s, 1.0) * lb_cor.a;
	float pulso = 0.85 + 0.15 * sin(vento.w * 2.1 + wp.x * 0.3);
	return c * (1.0 + lb_cor.rgb * s * 1.4 * pulso) + lb_cor.rgb * s * 0.012;
}
// textura de detalhe em TRIPLANAR com 2 escalas (macro e micro) giradas entre si: esconde a repetição sem custo
// de 'bombing'. Devolve RGBA (R valor, G cavidade, B máscara, A altura) e o normal perturbado.
vec2 rot2(vec2 p, float a) { float c = cos(a), s = sin(a); return vec2(c * p.x - s * p.y, s * p.x + c * p.y); }
