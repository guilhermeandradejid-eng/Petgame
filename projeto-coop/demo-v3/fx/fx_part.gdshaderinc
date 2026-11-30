// v3, efeitos: TODAS as partículas de efeito numa MultiMesh por modo de mistura (1 chamada de desenho por modo).
// Cada instância desenha uma FORMA (SDF recortada, 2-3 tons + beirada escura do próprio tom), nunca um borrão.
// Por instância:  base X = eixo (vetor no mundo: direção de esticar e meio comprimento; ou só o tamanho),
//                 base Y.x = meia largura;  COLOR = tom do corpo (rgb) e brilho (a);
//                 INSTANCE_CUSTOM = (forma, idade 0..1, semente, rotação); base Y.y = 'branco' (quanto o tom claro
//                 puxa para o branco: 0,72 é o de sempre; 0,2-0,4 guarda a cor da habilidade no aditivo).
// O decaimento é por EROSÃO (o desenho se come por dentro e pelas pontas) e por encolher o miolo, não por alfa.
// Incluído por fx_part_solido (MODO 0: recorte opaco), fx_part_veu (MODO 1: alfa chapado) e fx_part_add (MODO 2).
#include "res://shaders/comum.gdshaderinc"
uniform float alfa_veu = 0.6;

varying vec4 v_cust;
varying vec4 v_cor;
varying vec3 v_wp;
varying float v_branco;

#define FAISCA 0
#define ESTRELA 1
#define LASCA 2
#define SOPRO 3
#define GOTA 4
#define MOTE 5
#define TINTA 6
#define ANEL 7
#define ANEL_CHAO 8
#define HALO 9
#define RISCO 10
#define ANEL_PLANO 11
#define SOL 12
#define BRILHO 13
#define CRESCENTE 14
#define MAROLA 15
// v4 (vocabulário das habilidades): formas próprias para cada assinatura
#define QUEIMADO 16
#define MIRA 17
#define RUNA 18
#define RUNA_CHAO 19
#define FLOCO 20
#define PROVOCA 21
#define PLUMA 22
#define CRUZ 23

void vertex() {
	v_cust = INSTANCE_CUSTOM;
	v_cor = COLOR;
	v_branco = MODEL_MATRIX[1].y;
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 A = MODEL_MATRIX[0].xyz;
	float w = MODEL_MATRIX[1].x;
	int f = int(INSTANCE_CUSTOM.x + 0.5);
	vec3 V = normalize(CAMERA_POSITION_WORLD - c);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 P;
	if (f == FAISCA || f == GOTA || f == RISCO) {
		// esticada na direção do movimento, projetada no plano da tela (o encurtamento é natural)
		vec3 ax = A - V * dot(A, V);
		float L = length(ax);
		vec3 d = L > 1e-5 ? ax / L : up;
		vec3 s = normalize(cross(d, V));
		L = max(L, w);
		P = c + d * VERTEX.y * 2.0 * L + s * VERTEX.x * 2.0 * w;
	} else if (f == ANEL_CHAO || f == MAROLA) {
		float s = length(A) * 2.0;
		P = c + vec3(VERTEX.x, 0.0, VERTEX.y) * s;
	} else if (f == QUEIMADO || f == MIRA || f == RUNA_CHAO) {
		// deitadas no chão e giradas pela rotação da instância (queimadura, mira, runa que corre no chão)
		float s = length(A) * 2.0;
		float r = INSTANCE_CUSTOM.w;
		vec2 q = mat2(vec2(cos(r), sin(r)), vec2(-sin(r), cos(r))) * VERTEX.xy;
		P = c + vec3(q.x, 0.0, q.y) * s;
	} else if (f == ANEL_PLANO) {
		// anel num plano do mundo: A = normal do plano x meio tamanho (choque do escudo, soltura do arco, cura)
		float s = length(A) * 2.0;
		vec3 nn = A / max(length(A), 1e-5);
		vec3 t1 = normalize(cross(nn, abs(nn.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		vec3 t2 = cross(nn, t1);
		P = c + (t1 * VERTEX.x + t2 * VERTEX.y) * s;
	} else {
		float s = length(A) * 2.0;
		float r = INSTANCE_CUSTOM.w;
		vec2 q = mat2(vec2(cos(r), sin(r)), vec2(-sin(r), cos(r))) * VERTEX.xy;
		P = c + (right * q.x + up * q.y) * s;
	}
	v_wp = c;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(P, 1.0);
}

float hs(float x) { return fract(sin(x * 91.3458) * 47453.5453); }
// ruído de valor sem suavizar (quinas duras) para bordas desenhadas
float lnz(float x) { float i = floor(x); return mix(hs(i), hs(i + 1.0), fract(x)); }
// traço reto com ponta afinada (runas)
float traco(vec2 q, vec2 a, vec2 b, float w) {
	vec2 pa = q - a, ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return step(length(pa - ba * h), w);
}
// runa: haste vertical + diagonal + travessa sorteadas pela semente (a mesma mão de fx_consagra)
float runa_f(vec2 q, float id, float w) {
	float r = traco(q, vec2(0.0, -0.62), vec2(0.0, 0.62), w);
	r = max(r, traco(q, vec2(0.0, 0.62 - hs(id) * 0.6), vec2(0.46 * sign(hs(id + 1.0) - 0.5), 0.15 - hs(id + 2.0) * 0.45), w * 0.9));
	r = max(r, traco(q, vec2(-0.4, -0.15 + hs(id + 3.0) * 0.4), vec2(0.4, -0.3 + hs(id + 4.0) * 0.55), w * 0.85) * step(0.35, hs(id + 5.0)));
	return r;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	int f = int(v_cust.x + 0.5);
	float idade = clamp(v_cust.y, 0.0, 1.0);
	float sem = v_cust.z;
	vec3 hue = v_cor.rgb;
	float br = v_cor.a;
	vec3 claro = mix(hue, vec3(1.0), clamp(v_branco, 0.0, 1.0));
	vec3 escuro = hue * vec3(0.16, 0.2, 0.3);
	vec3 c = hue;
	float a = 0.0;
	float d = length(p);
	// r2b: largura de 1 px medida na própria distância (exata mesmo no chão em escorço)
	float px_ = max(fwidth(d), 1e-4);
	if (f == FAISCA) {
		// fuso: cabeça larga e redonda, cauda longa e fina; miolo claro que encolhe com a idade
		float t = p.y;
		float prof = t > 0.0 ? pow(max(1.0 - t, 0.0), 0.55) : pow(max(1.0 + t, 0.0), 1.6);
		prof *= (1.0 - idade * idade * 0.7);
		float x = abs(p.x) / max(prof, 1e-3);
		a = step(x, 1.0) * step(0.02, prof);
		float miolo = step(x, 0.5 * (1.0 - idade)) * step(-0.55 + idade, t);
		c = mix(hue, claro, miolo);
		c = mix(c, escuro, step(0.8, x) * 0.85);
	} else if (f == ESTRELA) {
		// estrela de contato: 4 pontas longas + 4 curtas (a 45 graus), corpo no tom do golpe, beirada escura do
		// próprio tom e miolo branco PEQUENO; as pontas afinam e encurtam com a idade (nunca vira mancha branca)
		float e = mix(0.5, 0.3, idade);
		float k1 = pow(abs(p.x), e) + pow(abs(p.y), e);
		vec2 r45 = vec2(p.x + p.y, p.x - p.y) * 0.7071;
		float k2 = pow(abs(r45.x), e) + pow(abs(r45.y), e);
		float raio = 1.0 - idade * 0.3;
		float r2 = raio * 0.52;
		a = max(step(k1, raio), step(k2, r2));
		float corpo = max(step(k1, raio * 0.8), step(k2, r2 * 0.78));
		float miolo = step(d, 0.2 * (1.0 - idade));
		c = mix(escuro, hue, corpo);
		c = mix(c, claro, step(k1, raio * 0.42) * (1.0 - idade * 0.7));
		c = mix(c, vec3(1.0), miolo);
	} else if (f == LASCA) {
		// lasca poligonal irregular (6 vértices sorteados), face de cima clara, face de baixo escura, beirada
		float ang = atan(p.y, p.x);
		float seg = 6.2831853 / 6.0;
		float i = floor((ang + 3.14159265) / seg);
		float a0 = i * seg - 3.14159265 + (hs(sem * 7.0 + i) - 0.5) * 0.5;
		float a1 = (i + 1.0) * seg - 3.14159265 + (hs(sem * 7.0 + mod(i + 1.0, 6.0)) - 0.5) * 0.5;
		float r0 = 0.55 + 0.4 * hs(sem * 3.0 + i);
		float r1 = 0.55 + 0.4 * hs(sem * 3.0 + mod(i + 1.0, 6.0));
		vec2 P0 = vec2(cos(a0), sin(a0)) * r0, P1 = vec2(cos(a1), sin(a1)) * r1;
		vec2 u = p / max(d, 1e-4);
		vec2 e1 = P1 - P0;
		float re = (P0.x * e1.y - P0.y * e1.x) / max(u.x * e1.y - u.y * e1.x, 1e-4);
		re *= (1.0 - idade * 0.6);
		a = step(d, re);
		vec2 ld = normalize(vec2(hs(sem) - 0.5, 0.6));
		float lit = step(0.05, dot(p, ld));
		c = mix(hue * 0.62, hue * 1.25 + 0.02, lit);
		c = mix(c, escuro * 0.8, step(re * 0.78, d));
	} else if (f == SOPRO || f == TINTA) {
		// volume desenhado: borda em lóbulos (não círculo), luz de cima recortada, beirada; erosão por buracos
		float ang = atan(p.y, p.x);
		float lob = 0.74 + 0.1 * sin(ang * 3.0 + sem * 6.0) + 0.06 * sin(ang * 5.0 + sem * 11.0) + 0.04 * sin(ang * 9.0 + sem * 3.0);
		lob *= (1.0 - idade * 0.15);
		float n = vnoise(p * 2.6 + sem * 13.0) * 0.65 + vnoise(p * 6.0 - sem * 5.0) * 0.35;
#if MODO == 1
		float er = idade * idade * 1.2 - 0.15 + (d / lob) * 0.3 * idade;
#else
		float er = idade * 1.15 - 0.12 + (d / lob) * 0.35 * idade;
#endif
		a = step(d, lob) * step(er, n);
		float borda = step(lob * 0.8, d) + step(n, er + 0.06) * step(0.05, idade);
		if (f == SOPRO) {
			// r1: poeira ILUMINADA pela cena (não unshaded): normal de esfera no disco, lambert da chave fria de cima,
			// luzes de efeito fxl0..3, poças quentes das lanternas e dos postes; fica escura no escuro
			vec3 Vv = normalize(CAMERA_POSITION_WORLD - v_wp);
			vec3 rr_ = INV_VIEW_MATRIX[0].xyz; vec3 uu_ = INV_VIEW_MATRIX[1].xyz;
			vec2 pn = p / max(lob, 0.01);
			vec3 nrm = normalize(rr_ * pn.x + uu_ * pn.y + Vv * sqrt(max(1.0 - dot(pn, pn), 0.05)));
			float key = 0.32 + 0.38 * smoothstep(-0.2, 0.7, nrm.y);
			vec3 lit = vec3(0.55, 0.62, 0.78) * key;
			lit += luz_fx(v_wp, nrm) * 0.8;
			float sp = poca_k(lq0, v_wp) + poca_k(lq1, v_wp) + poca_k(lq2, v_wp) + poca_k(lq3, v_wp) + poca_k(lq4, v_wp)
				+ poca_k(lq5, v_wp) + poca_k(lq6, v_wp) + poca_k(lq7, v_wp) + poca_k(lq8, v_wp) + poca_k(lq9, v_wp);
			lit += vec3(1.0, 0.66, 0.36) * min(sp, 1.2) * 0.55;
			float luz = step(length(p - vec2(-0.22, 0.26)), lob * 0.62);
			c = hue * lit * mix(1.0, 1.18, luz);
			// beirada escura do próprio tom na erosão (2 tons)
			c = mix(c, c * 0.55, clamp(borda, 0.0, 1.0) * 0.75);
		} else {
			// tinta/fuligem: corpo quase preto, a beirada acesa no tom (a vida que escapa)
			c = mix(vec3(0.018, 0.014, 0.024), hue * 0.9, clamp(borda, 0.0, 1.0));
			c = mix(c, hue * 1.4, step(lob * 0.9, d) * (1.0 - idade));
		}
	} else if (f == GOTA) {
		// gota: cabeça redonda na frente do movimento, cauda afilada; brilho pintado
		vec2 q = vec2(p.x, p.y);
		float cab = length(q - vec2(0.0, 0.45)) - 0.5;
		float prof = (q.y + 1.0) / 1.5;
		float cauda = abs(q.x) - 0.5 * clamp(prof, 0.0, 1.0);
		float sd = min(cab, max(cauda, q.y > 0.45 ? 1.0 : -1.0));
		sd = q.y < -1.0 ? 1.0 : sd;
		a = step(sd, 0.0) * step(idade, 0.98);
		float hl = step(length(q - vec2(-0.18, 0.62)), 0.16);
		c = mix(hue, escuro, step(-0.14, sd));
		c = mix(c, claro * 1.2, hl);
	} else if (f == MOTE) {
		// esporo/brasa: miolo e 4 raios finos que piscam (cintila pela semente e pelo tempo)
		float tw = 0.5 + 0.5 * sin(TIME * 0.0 + sem * 40.0 + v_wp.y * 3.0 + idade * 25.0);
		float raio_len = 0.45 + 0.55 * tw;
		float cruz = min(abs(p.x) * 6.0 + abs(p.y) / raio_len, abs(p.y) * 6.0 + abs(p.x) / raio_len);
		float miolo = step(d, 0.3);
		a = max(miolo, step(cruz, 1.0));
		c = mix(hue, claro * 1.2, step(d, 0.16));
		if (MODO == 0) c = mix(c, escuro, step(0.22, d) * miolo);
	} else if (f == SOL) {
		// explosão de luz sagrada: 12 raios alternados (longos e curtos), anel quebrado e miolo; degraus de tom
		float ang = atan(p.y, p.x) + sem;
		float n12 = ang * 12.0 / 6.2831853;
		float tri = abs(fract(n12) - 0.5) * 2.0;
		float longo = step(0.5, fract(floor(n12) * 0.5));
		float rr = mix(0.3, mix(0.62, 1.0, longo) * (1.0 - idade * 0.35), pow(1.0 - tri, 2.2));
		float aro = 0.0;
		a = max(step(d, rr), aro);
		c = mix(escuro, hue, step(d, rr * 0.86));
		c = mix(c, claro, step(d, 0.3 * (1.0 - idade * 0.6)));
		c = mix(c, vec3(1.0), step(d, 0.14 * (1.0 - idade)));
		c = mix(c, claro, aro);
	} else if (f == BRILHO) {
		// losango de luz (cura): miolo claro, corpo no tom, beirada escura e uma cruz fina que pisca
		float dm = abs(p.x) + abs(p.y) * 0.8;
		float tw = 0.5 + 0.5 * sin(sem * 40.0 + idade * 30.0);
		float cruz = min(abs(p.x) * 10.0 + abs(p.y), abs(p.y) * 10.0 + abs(p.x)) ;
		float raio = 0.55 * (1.0 - idade * 0.5);
		a = max(step(dm, raio), step(cruz, 0.9 * tw * (1.0 - idade)));
		c = mix(hue, claro, step(dm, raio * 0.55));
		c = mix(c, escuro, step(raio * 0.82, dm) * step(dm, raio));
	} else if (f == CRESCENTE) {
		// meia-lua de ar (onda de choque vista de frente): círculo menos círculo deslocado, quebra com a idade
		float r0 = 0.95;
		float dentro = length(p - vec2(0.0, -0.42 - idade * 0.2));
		float corpo = step(d, r0) * step(0.78 + idade * 0.12, dentro) * step(-0.2, p.y);
		float quebra = step(idade * 0.9 - 0.1, vnoise(p * 5.0 + sem * 7.0));
		a = corpo * quebra;
		c = mix(hue, claro, step(0.86, d));
		c = mix(c, escuro, step(dentro, 0.86 + idade * 0.12));
	} else if (f == ANEL || f == ANEL_CHAO || f == ANEL_PLANO) {
		// r2b: ONDA DE CHOQUE fina (sem tracejado): frente nítida de ~1,5 px na tela, cauda macia para dentro que
		// AFINA enquanto cresce (largura de 0,2 a 0,015 do raio), alfa (1-idade)^2 e erosão por ruído na saída
		float rr = 0.86;
		float esp = max(mix(0.22, 0.015, sqrt(idade)), px_ * 1.5);
		float k = d - rr;
		float frente = 1.0 - smoothstep(-px_ * 0.5, px_ * 1.2, k);
		float tras = smoothstep(-esp, 0.0, k);
		float nz = vnoise(p / max(d, 1e-3) * 2.2 + sem * 9.0) * 0.6 + vnoise(p * 7.0 + sem * 3.0) * 0.4;
		float er = smoothstep(idade * 1.05 - 0.12, idade * 1.05 + 0.02, nz);
		a = frente * tras * tras * pow(1.0 - idade, 2.0) * er;
		float fio = (1.0 - smoothstep(px_ * 0.3, px_ * 1.6, abs(k + px_ * 0.6)));
		c = mix(hue, claro, 0.35 + 0.65 * fio);
		a = max(a, fio * pow(1.0 - idade, 1.6) * er * 0.9);
	} else if (f == MAROLA) {
		// r2b: marola d'água contínua e fina (2 px), um aro interno mais fraco; some por alfa e afina
		float w = max(0.018 * (1.0 - idade), px_ * 0.7);
		float r1 = 1.0 - smoothstep(w, w + px_ * 1.2, abs(d - 0.86));
		float r2 = (1.0 - smoothstep(w * 0.7, w * 0.7 + px_ * 1.2, abs(d - 0.64 - 0.1 * idade))) * 0.45;
		a = max(r1, r2) * pow(1.0 - idade, 1.5) * 0.55;
		c = claro;
	} else if (f == HALO) {
		// r2b: brilho LISO (sem degraus nem disco chapado): núcleo pequeno e queda suave até zero na borda do cartão
		float q = clamp(1.0 - d, 0.0, 1.0);
		a = q * q * q * 0.55 + exp(-d * d * 18.0) * 0.45;
		c = mix(hue, claro, exp(-d * d * 30.0) * 0.6);
	} else if (f == QUEIMADO) {
		// QUEIMADURA de Lichtenberg (no chão): fuligem escura em lóbulos e galhos que se ramificam; no aditivo só os
		// galhos em brasa, que esfriam na 1ª metade da idade; na 2ª metade tudo se come por ruído
		float ang = atan(p.y, p.x);
		float gal = 0.0; float fio = 0.0;
		for (int i = 0; i < 6; i++) {
			float fi = float(i);
			float a0 = fi * 1.0472 + (hs(sem + fi) - 0.5) * 0.9;
			float len = 0.55 + 0.42 * hs(sem * 3.0 + fi);
			float off = (lnz(d * 6.0 + fi * 5.0 + sem * 3.0) - 0.5) * 0.55 + (lnz(d * 17.0 + fi * 2.0 + sem) - 0.5) * 0.18;
			float da = abs(mod(ang - a0 - off + 3.14159265, 6.2831853) - 3.14159265) * d;
			float w = 0.07 * (1.0 - d / len) * step(d, len);
			gal = max(gal, step(da, w)); fio = max(fio, step(da, w * 0.42));
			float lado = sign(hs(fi + sem * 7.0) - 0.5);
			float db = abs(mod(ang - a0 - off - lado * 0.9 * (d - len * 0.4) + 3.14159265, 6.2831853) - 3.14159265) * d;
			float wb = 0.04 * (1.0 - d / len) * step(len * 0.4, d) * step(d, len * 0.85);
			gal = max(gal, step(db, wb)); fio = max(fio, step(db, wb * 0.42));
		}
		float lob = 0.3 + 0.12 * vnoise(p * 4.0 + sem * 9.0);
		float miolo = step(d, lob);
		float fuli = step(d, 0.62 + 0.2 * vnoise(p * 2.5 + sem * 5.0)) * step(0.45, vnoise(p * 5.0 - sem * 3.0) + 0.35 * (1.0 - d));
		float er = step(clamp(idade * 2.0 - 1.0, 0.0, 1.0) * 1.1, vnoise(p * 6.0 + sem * 11.0) * 0.9 + 0.05);
		float brasa = 1.0 - smoothstep(0.0, 0.55, idade);
#if MODO == 2
		a = max(fio, miolo * step(d, lob * 0.6) * 0.5) * brasa * er;
		c = mix(hue, claro, fio * brasa);
#else
		a = max(max(gal, miolo), fuli) * er;
		c = mix(vec3(0.02, 0.018, 0.02), hue * 0.12, fuli * (1.0 - miolo));
		c = mix(c, hue * mix(0.18, 0.75, brasa), gal);
		c = mix(c, vec3(0.012, 0.01, 0.014), miolo * (1.0 - gal));
#endif
	} else if (f == MIRA) {
		// MIRA no chão: aro tracejado que gira (a rotação vem da instância), aro interno fino, 4 marcas que apontam
		// para o centro e um ponto; o véu desenha o mesmo traço grosso e escuro por baixo (borda escura)
#if MODO == 1
		float wx = 2.6;
#else
		float wx = 1.0;
#endif
		float ang = atan(p.y, p.x);
		float w1 = max(0.022, px_ * 1.2) * wx;
		float aro = step(abs(d - 0.88), w1) * step(0.3, fract(ang * 12.0 / 6.2831853));
		float aro2 = step(abs(d - 0.56), w1 * 0.6);
		vec2 q = abs(p);
		float marca = max(step(q.x, w1 * 1.3) * step(0.62, q.y) * step(q.y, 0.8), step(q.y, w1 * 1.3) * step(0.62, q.x) * step(q.x, 0.8));
		float ponto = step(d, 0.05 * wx);
		a = max(max(aro, aro2), max(marca, ponto));
		a *= step(idade, vnoise(p * 7.0 + sem * 5.0) * 0.8 + 0.25);
		c = mix(hue, claro, max(marca, ponto));
#if MODO == 1
		c = escuro * 0.7;
#endif
	} else if (f == RUNA || f == RUNA_CHAO) {
		// RUNA: glifo de 3 traços (sorteado pela semente) dentro de um aro fino; corpo no tom, miolo claro e beirada
		// escura; com a idade os traços afinam e se comem
		float w = 0.11 * (1.0 - idade * 0.5);
		float rn = runa_f(p * 1.12, floor(sem * 7.0), w);
		float rn2 = runa_f(p * 1.12, floor(sem * 7.0), w * 0.45);
		float aro = step(abs(d - 0.86), 0.045 * (1.0 - idade * 0.6));
		float fora = runa_f(p * 1.12, floor(sem * 7.0), w * 1.7) + step(abs(d - 0.86), 0.09);
		float er = step(idade * 1.1 - 0.1, vnoise(p * 6.0 + sem * 3.0));
		a = max(max(rn, aro), clamp(fora, 0.0, 1.0) * step(0.5, float(MODO == 0))) * er;
		c = mix(escuro, hue, max(rn, aro));
		c = mix(c, claro, rn2);
	} else if (f == FLOCO) {
		// FLOCO de neve: 6 braços com 2 pares de galhos, miolo claro e beirada escura; os braços encurtam com a idade
		float ang = atan(p.y, p.x);
		float seg = 6.2831853 / 6.0;
		float af = abs(mod(ang + 3.14159265 + sem, seg) - seg * 0.5);
		vec2 q = vec2(cos(af), sin(af)) * d;
		float L = 0.92 * (1.0 - idade * 0.55);
		float w = 0.075;
		float braco = step(q.y, w) * step(q.x, L);
		float g1 = traco(q, vec2(0.4 * L, 0.0), vec2(0.62 * L, 0.2 * L), w * 0.8);
		float g2 = traco(q, vec2(0.66 * L, 0.0), vec2(0.82 * L, 0.13 * L), w * 0.7);
		float corpo = max(braco, max(g1, g2));
		float miolo = step(d, 0.2);
		a = max(corpo, miolo);
		c = mix(hue, claro, step(q.y, w * 0.4) * step(q.x, L * 0.8) + step(d, 0.12));
		c = mix(c, escuro, step(w * 0.72, q.y) * braco * (1.0 - max(g1, g2)));
	} else if (f == PROVOCA) {
		// PROVOCA: a 'veia de raiva' de anime: 4 colchetes curvos com vão nos eixos; vermelho com contorno escuro
		vec2 q = abs(p);
		vec2 cc = vec2(0.76, 0.76);
		float rr = 0.62;
		float k = length(q - cc) - rr;
		float lado = step(q.x, cc.x) * step(q.y, cc.y);
		float w = 0.11;
		a = step(abs(k), w * 1.6) * lado;
		c = mix(escuro * 0.5, hue, step(abs(k), w));
		c = mix(c, claro, step(abs(k + 0.02), w * 0.32));
	} else if (f == PLUMA) {
		// PLUMA (pena): vexilo assimétrico com raque, barbas em diagonal e um corte; cai girando (a rotação é da instância)
		float x = p.x - 0.06 * p.y * p.y;
		float lx = x / max(0.34 * sqrt(max(1.0 - p.y * p.y, 0.0)) * (x < 0.0 ? 0.8 : 1.0), 1e-3);
		float corpo = step(abs(lx), 1.0) * step(-0.95, p.y) * step(p.y, 0.92);
		float corte = step(abs(p.y - 0.15 - 0.4 * x), 0.04) * step(0.0, x);
		float raque = step(abs(x), 0.03) * step(-1.0, p.y) * step(p.y, 0.92);
		a = max(corpo * (1.0 - corte), raque) * step(idade * 1.2 - 0.15, vnoise(p * 6.0 + sem));
		float barba = step(0.5, fract((p.y - abs(x) * 0.8) * 9.0));
		c = mix(hue, claro, barba * 0.6);
		c = mix(c, escuro, step(0.82, abs(lx)) * corpo);
		c = mix(c, claro, raque);
	} else if (f == CRUZ) {
		// CRUZ de pontas abertas (luz sagrada): braços que alargam para fora, miolo claro, beirada escura
		vec2 q = abs(p);
		float L = 0.95 * (1.0 - idade * 0.4);
		float bv = step(q.x, 0.1 + 0.2 * q.y) * step(q.y, L);
		float bh = step(q.y, 0.1 + 0.2 * q.x) * step(q.x, L);
		float corpo = max(bv, bh);
		a = corpo;
		c = mix(hue, claro, max(step(q.x, 0.05 + 0.08 * q.y) * step(q.y, L * 0.8), step(q.y, 0.05 + 0.08 * q.x) * step(q.x, L * 0.8)));
		c = mix(c, escuro, max(step(0.08 + 0.17 * q.y, q.x) * bv, step(0.08 + 0.17 * q.x, q.y) * bh));
	} else if (f == RISCO) {
		a = step(abs(p.x), 0.6 * (1.0 - idade * 0.5)) * step(abs(p.y), 0.95);
		c = mix(hue, claro, step(0.5, p.y));
	}
#if MODO == 0
	if (a < 0.5) discard;
#elif MODO == 1
	if (a < 0.5) discard;
	ALPHA = alfa_veu * clamp(br, 0.0, 1.0);
#else
	if (a < 0.01) discard;
#endif
	vec3 col = c;
	if (MODO == 2) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		col = c * a * min(br, 1.2) * 0.75;
#else
		col = c * a * br;
#endif
	} else if (MODO == 0) {
		col = c * max(br, 0.0);
	} else {
		col = c;
	}
	vec4 fg = atmos_k(v_wp, CAMERA_POSITION_WORLD);
	if (MODO == 2) col *= (1.0 - fg.a);
	else col = mix(col, fg.rgb, fg.a);
	ALBEDO = saida(col);
}
