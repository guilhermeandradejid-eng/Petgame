// v3, efeitos: marcas no chão sobre uma grade que acompanha o relevo (sem Decal, que não existe no Compatibility).
// UV de 0 a 1 cobre um disco de raio R. Desenhos: 0 CHOQUE (onda de poeira), 1 RACHAS (cratera e rachas que
// esfriam), 2 MANCHA (tinta da morte), 3 MANCHA CLARA (poça com brilho), 9 GELO (poça congelada / gelo no chão), 4 ONDAS (anéis d'água), 5 FRENTE (faixa da
// Respiração), 6 SOMBRA (a viga chegando).
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, blend_mix;
#include "res://shaders/comum.gdshaderinc"
uniform int desenho = 0;
uniform float prog = 0.0;
uniform float idade = 0.0;
uniform float calor = 0.0;
uniform float some = 0.0;
uniform vec3 cor : source_color = vec3(0.5);
uniform vec3 cor2 : source_color = vec3(1.0, 0.6, 0.2);
uniform float semente = 0.0;
uniform float tempo = 0.0;
uniform float R = 1.0;
uniform vec2 setor_dir = vec2(1.0, 0.0);   // desenhos 0 e 6: direção do setor / da faixa (xz)
uniform float setor = -1.0;                // cos do meio ângulo do setor (-1 = círculo inteiro)
uniform float larg = 0.0;                  // desenho 6: > 0 FAIXA (meia largura em UV); < 0 ANEL (meia largura -larg em prog)
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hs(float x) { return fract(sin(x * 91.3458) * 47453.5453); }
float lnz(float x) { float i = floor(x); return mix(hs(i), hs(i + 1.0), fract(x)); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float ang = atan(p.y, p.x);
	vec3 c = cor; float a = 0.0;
	float n = vnoise(p * 3.0 * R + semente * 17.0) * 0.6 + vnoise(p * 8.0 * R - semente * 3.0) * 0.4;
	float px_ = max(fwidth(d), 1e-4);
	if (desenho == 0) {
		// r2b: ONDA DE POEIRA fina: frente nítida (~1,5 px) que afina enquanto cresce, cauda macia para dentro,
		// erosão por ruído na saída (nada de faixa grossa nem segmentos)
		float k = d - prog;
		float esp = max(mix(0.16, 0.03, sqrt(idade)), px_ * 2.0);
		float frente = 1.0 - smoothstep(-px_ * 0.5, px_ * 1.5, k);
		float tras = smoothstep(-esp, 0.0, k);
		float er = smoothstep(idade * 1.05 - 0.12, idade * 1.05 + 0.03, n);
		a = frente * tras * tras * 0.38 * pow(1.0 - idade, 1.4) * er;
		c = mix(cor * 0.75, cor * 1.3 + 0.03, tras * tras);
		a *= smoothstep(1.0, 0.97, d);
		a *= smoothstep(setor - 0.08, setor + 0.08, dot(normalize(p + 1e-4), normalize(setor_dir)) + n * 0.15);
	} else if (desenho == 1) {
		float acc = 0.0;
		for (int i = 0; i < 8; i++) {
			float fi = float(i);
			float a0 = fi * 0.785 + (hs(semente + fi) - 0.5) * 0.6;
			float len = (0.55 + 0.45 * hs(semente * 3.0 + fi)) * prog;
			float off = (lnz(d * 7.0 + fi * 5.0 + semente) - 0.5) * 0.32 + (lnz(d * 19.0 + fi * 2.0) - 0.5) * 0.1;
			float da = abs(mod(ang - a0 - off + 3.14159265, 6.2831853) - 3.14159265) * d;
			float w = 0.045 * (1.0 - d / max(len, 0.01)) * step(d, len);
			acc = max(acc, step(da, w));
			// galho
			float da2 = abs(mod(ang - a0 - off - 0.5 * (d - len * 0.45) + 3.14159265, 6.2831853) - 3.14159265) * d;
			acc = max(acc, step(da2, 0.025 * (1.0 - d / max(len, 0.01))) * step(len * 0.45, d) * step(d, len * 0.85) * step(0.5, hs(fi + semente * 7.0)));
		}
		float cr = 0.28 * prog * (0.85 + 0.3 * n);
		float cratera = step(d, cr);
		float borda = step(d, cr * 1.25) * (1.0 - cratera) * step(0.45, lnz(ang * 6.0 + semente));
		float sob = step(some, n * 0.85 + 0.1 + (1.0 - d) * 0.1);
		a = max(max(acc, cratera * 0.85), borda) * sob;
		vec3 frio = cor * 0.32;
		vec3 quente = mix(cor2, vec3(1.0, 0.95, 0.8), step(0.6, calor) * acc);
		c = mix(frio, quente * (1.0 + calor), calor * acc);
		c = mix(c, cor * mix(0.5, 0.22, cratera), cratera * (1.0 - acc * calor));
		c = mix(c, cor * 1.25, borda);
	} else if (desenho == 2 || desenho == 3) {
		float lob = 0.62 + 0.12 * sin(ang * 4.0 + semente * 5.0) + 0.08 * sin(ang * 7.0 + semente * 2.0) + 0.05 * sin(ang * 13.0 + semente);
		float corpo = step(d, lob * prog);
		float gotas = 0.0;
		for (int i = 0; i < 7; i++) {
			float fi = float(i);
			float aa = hs(semente * 5.0 + fi) * 6.2831853;
			float rr = (0.78 + 0.2 * hs(fi + semente)) * prog;
			vec2 q = vec2(cos(aa), sin(aa)) * rr;
			gotas = max(gotas, step(length(p - q), (0.04 + 0.05 * hs(fi * 3.0 + semente)) * prog));
		}
		float sob = step(some * 1.1, n);
		a = max(corpo, gotas) * sob;
		float beira = step(lob * prog * 0.84, d) * corpo;
		float brilho = step(abs(length(p - vec2(0.06, -0.08) * prog) - 0.4 * prog), 0.022 * prog) * step(0.55, dot(normalize(p + 1e-4), vec2(-0.6, 0.8))) * corpo;
		if (desenho == 2) {
			c = vec3(0.02, 0.015, 0.03);
			c = mix(c, cor2 * 0.8, beira * (1.0 - idade));
			c = mix(c, vec3(0.16, 0.14, 0.2), brilho * (1.0 - idade * 0.6));
		} else {
			float rach = step(vnoise(p * 9.0 + semente) , 0.12) * idade;
			c = mix(cor, cor * 0.45, beira);
			c = mix(c, cor * 1.6 + 0.05, brilho * (1.0 - idade * 0.7));
			c = mix(c, cor * 0.55, idade * 0.5);
			c = mix(c, cor * 0.2, rach);
		}
	} else if (desenho == 4) {
		// r2b: marolas contínuas e finas (2 px) que abrem, afinam e somem por alfa
		float acc = 0.0;
		for (int i = 0; i < 3; i++) {
			float ph = fract(tempo * 0.9 + float(i) * 0.333 + semente);
			float w = max(0.012 * (1.0 - ph), px_ * 0.7);
			acc = max(acc, (1.0 - smoothstep(w, w + px_ * 1.2, abs(d - ph * 0.95))) * pow(1.0 - ph, 1.5));
		}
		a = acc * 0.45 * prog;
		c = cor * 1.6;
	} else if (desenho == 5) {
		// r2b: frente da Respiração: faixa macia e um fio fino na frente
		float k = d - prog;
		float fio = 1.0 - smoothstep(px_ * 0.5, px_ * 1.8, abs(k));
		float band = smoothstep(-0.12, 0.0, k) * (1.0 - smoothstep(0.0, px_ * 2.0, k)) * 0.3;
		a = max(band, fio * 0.7) * (1.0 - idade) * step(d, 1.0) * smoothstep(0.2, 0.6, n + 0.3);
		c = mix(cor, cor2, fio);
	} else if (desenho == 7) {
		// CONSAGRAR: círculo de luz sagrada desenhado no chão. Aro duplo com marcas (como um relógio de sol),
		// 8 raios que giram devagar, miolo em degraus; nasce do centro (prog) e some por erosão (some).
		float r = prog;
		float aro = step(abs(d - r * 0.95), 0.022) + step(abs(d - r * 0.83), 0.01);
		float marcas = step(abs(d - r * 0.89), 0.025) * step(0.9, abs(cos((ang + tempo * 0.4) * 12.0)));
		float raios = step(0.965, abs(cos((ang - tempo * 0.25) * 4.0))) * step(d, r * 0.78) * step(r * 0.2, d);
		float miolo = step(d, r * 0.78) * (0.22 + 0.18 * step(d, r * 0.45));
		float sob = step(some, n * 0.9 + 0.08);
		a = clamp(max(max(aro, marcas), max(raios * 0.8, miolo)), 0.0, 1.0) * sob;
		c = mix(cor, cor2, clamp(aro + marcas + raios, 0.0, 1.0));
		c *= 1.0 + calor * 0.6;
	} else if (desenho == 8) {
		// ANEL DO JOGADOR: aro na cor do jogador com 4 dentes (frente marcada) e sombra de contato no meio
		float aro = step(abs(d - 0.82), 0.045) * step(0.16, abs(fract((ang + 0.785) / 1.5708) - 0.5) * 2.0);
		float dente = step(abs(d - 0.82), 0.12) * step(abs(ang - 1.5708), 0.12);
		float sombra = step(d, 0.62) * 0.35 + step(d, 0.4) * 0.2;
		a = max(max(aro, dente) * prog, sombra);
		c = mix(vec3(0.0), cor, step(0.5, max(aro, dente)));
	} else if (desenho == 9) {
		// GELO: lâmina de gelo no chão. Borda irregular de geada (franjas), corpo azul-gelo com placas (células),
		// fissuras brancas, reflexo em faixa e brilhos que piscam; nasce do centro (prog) e derrete por erosão (some).
		float lob = 0.8 + 0.08 * sin(ang * 5.0 + semente * 3.0) + 0.06 * sin(ang * 11.0 + semente);
		float corpo = step(d, lob * prog);
		float franja = step(d, (lob + 0.1 * step(0.6, vnoise(vec2(ang * 9.0, semente)))) * prog) * step(lob * prog * 0.92, d);
		vec2 cp = p * 4.0 * R;
		vec2 ci = floor(cp + vec2(vnoise(cp * 0.7) * 0.6));
		float placa = hs(ci.x * 13.1 + ci.y * 7.7 + semente);
		float fz = abs(vnoise(p * 6.0 * R + semente * 3.0) - 0.5);
		float fiss = step(fz, 0.018);
		float faixa = step(abs(p.x * 0.7 + p.y * 0.7 - 0.25 + 0.1 * sin(tempo * 0.5)), 0.05) * corpo;
		float sob = step(some, n * 0.9 + 0.06);
		a = (max(corpo * (0.62 + 0.18 * placa), franja * 0.9)) * sob;
		c = mix(cor, cor2, placa * 0.35);
		c = mix(c, vec3(0.95, 0.99, 1.0), max(fiss * 0.8, faixa * 0.45));
		c = mix(c, vec3(0.92, 0.97, 1.0), franja);
		float br = step(0.985, hs(floor(p.x * 40.0) * 3.1 + floor(p.y * 40.0) * 7.3 + floor(tempo * 4.0))) * corpo;
		c = mix(c, vec3(1.3), br);
		c = mix(c, c * 0.7, idade * 0.5);
	} else if (desenho == 6) {
		// r2b: telegrafia (sombra que chega): preenchimento que cresce do centro, borda de 1-2 px.
		// v4: a FORMA do golpe. Disco (padrão); SETOR (setor > -1: cone/arco a partir do centro, na direção setor_dir,
		// com as bordas retas desenhadas); FAIXA (larg > 0: linha/investida ao longo de setor_dir, cresce do começo
		// para a ponta); ANEL (larg < 0: onda de choque em prog, meia largura -larg, com o alcance máximo marcado).
		vec2 sd_dir = normalize(setor_dir + vec2(1e-5, 0.0));
		if (larg > 0.0) {
			float al = dot(p, sd_dir);                               // -1 no começo, 1 na ponta
			float lt = abs(dot(p, vec2(-sd_dir.y, sd_dir.x)));
			float sdr = max(abs(al) - 0.97, lt - larg);            // distância ao retângulo (< 0 dentro)
			float pxs = max(fwidth(sdr), 1e-4);
			float gq = (al + 1.0) * 0.5;
			float rr = prog * (0.96 + 0.04 * n);
			float dentro = 1.0 - smoothstep(-pxs, pxs, sdr);
			float s1 = dentro * (1.0 - smoothstep(rr - pxs * 0.5, rr + pxs * 0.5, gq));
			float aro = (1.0 - smoothstep(pxs * 0.4, pxs * 1.6, abs(sdr))) * step(0.001, prog);
			float fa = s1 * (0.14 + 0.14 * smoothstep(0.3, 1.0, gq / max(rr, 1e-3)));
			float fr = (1.0 - smoothstep(pxs * 0.3, pxs * 1.3, abs(gq - rr) * 2.0)) * dentro * step(0.02, prog) * 0.6;
			a = fa + aro * 0.3 + fr;
			c = cor * clamp((aro * 0.3 + fr) / max(a, 1e-3), 0.0, 1.0) * 1.4;
		} else if (larg < 0.0) {
			float w = -larg;
			float k = d - prog;
			float banda = 1.0 - smoothstep(w - px_, w + px_, abs(k));
			float frente = 1.0 - smoothstep(px_ * 0.4, px_ * 1.8, abs(k - w));
			float tras = (1.0 - smoothstep(px_ * 0.4, px_ * 1.4, abs(k + w))) * 0.35;
			float limite = (1.0 - smoothstep(px_ * 0.4, px_ * 1.6, abs(d - 0.97))) * 0.16;
			// o miolo da banda se come pelo ruído e tudo apaga perto do alcance máximo
			float fa = banda * (0.16 + 0.24 * smoothstep(-w, w, k)) * smoothstep(prog * 0.7 - 0.1, prog * 0.7 + 0.05, n + 0.25);
			a = (fa + frente * 0.85 + tras + limite) * (1.0 - smoothstep(0.86, 1.0, prog));
			c = mix(cor * 1.4, cor * 0.6 + 0.6, frente);
		} else {
			float rr = prog * (0.94 + 0.06 * n);
			float s1 = smoothstep(rr + px_, rr - px_, d);
			float aro = (1.0 - smoothstep(px_ * 0.4, px_ * 1.6, abs(d - 0.97))) * step(0.001, prog);
			float fr = (1.0 - smoothstep(px_ * 0.3, px_ * 1.3, abs(d - rr))) * step(0.02, prog) * 0.55;
			float msk = 1.0;
			float ka = 0.18;
			if (setor > -0.999) {
				// setor: meio ângulo acos(setor); distância (com sinal) até a borda reta mais perto
				float ha = acos(clamp(setor, -1.0, 1.0));
				float ap = acos(clamp(dot(p / max(d, 1e-4), sd_dir), -1.0, 1.0));
				float sds = d * sin(clamp(ap - ha, -1.5707, 1.5707));
				float pxs = max(fwidth(sds), 1e-4);
				msk = 1.0 - smoothstep(-pxs, pxs, sds);
				float borda = (1.0 - smoothstep(pxs * 0.4, pxs * 1.6, abs(sds))) * step(d, 0.97) * step(0.001, prog);
				aro = max(aro * msk, borda);
				ka = 0.3;
			}
			float fa = s1 * msk * (0.12 + 0.14 * smoothstep(0.3, 1.0, d / max(rr, 1e-3)));
			fr *= msk;
			a = fa + aro * ka + fr;
			c = cor * clamp((aro * ka + fr) / max(a, 1e-3), 0.0, 1.0) * 1.4;
		}
	}
	if (a < 0.004) discard;
	vec4 fg = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(c, fg.rgb, fg.a));
	ALPHA = clamp(a, 0.0, 1.0);
}
