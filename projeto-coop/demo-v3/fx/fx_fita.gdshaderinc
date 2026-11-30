// v3, efeitos: fitas viradas para a câmera (montadas na CPU numa ImmediateMesh por modo de mistura).
// UV.x ao longo (0 = cabeça) e UV.y através (0..1); UV2.x = desenho + semente (parte inteira e fração);
// UV2.y = idade 0..1 (ou fase, na água); COLOR = tom (rgb) e brilho (a).
// Desenhos: 0 RAIO (miolo, corpo, beirada), 1 RASTRO (miolo afinando, tracejado na cauda), 2 GOLPE (arco de golpe com
// gume claro e estrias que se comem), 3 CORDA (fios torcidos), 4 FIO D'ÁGUA (estrias que descem e se partem em gotas).
// v4: 12 SULCO (rasgo no chão: fundo escuro, lábios de terra clara, brasas que esfriam) e 13 RASGO (fenda no ar: duas
// linhas finas com núcleo claro que se fecham das pontas para o meio, como um zíper).
#include "res://shaders/comum.gdshaderinc"
uniform float alfa_veu = 0.7;
varying vec3 v_wp;
varying vec4 v_cor;
varying vec2 v_uv2;
void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_cor = COLOR;
	v_uv2 = UV2;
}
float hs(float x) { return fract(sin(x * 91.3458) * 47453.5453); }
float lnz(float x) { float i = floor(x); return mix(hs(i), hs(i + 1.0), fract(x)); }
void fragment() {
	float des = floor(v_uv2.x + 0.001);
	float sem = fract(v_uv2.x) * 10.0;
	float idade = v_uv2.y;
	float u = UV.x;
	float v = UV.y;
	float vv = abs(v * 2.0 - 1.0);
	vec3 hue = v_cor.rgb;
	float br = v_cor.a;
	vec3 claro = mix(hue, vec3(1.0), 0.75);
	vec3 escuro = hue * vec3(0.12, 0.2, 0.32);
	vec3 c = hue;
	float a = 0.0;
	if (des < 0.5) {
#if MODO == 2
		a = step(vv, 1.0) * 0.3 + step(vv, 0.5) * 0.35;
		c = hue;
#else
		a = step(vv, 1.0);
		c = mix(escuro, hue, step(vv, 0.62));
		c = mix(c, claro * 1.2, step(vv, 0.26 * (1.0 - idade * 0.8)));
#endif
	} else if (des < 1.5) {
		float dash = step(fract(u * 5.0 - sem), 1.0 - u * 0.75);
		a = step(vv, 1.0) * step(u, 1.0 - idade) * mix(1.0, dash, step(0.35, u));
		c = mix(escuro, hue, step(vv, 0.7));
		c = mix(c, claro * 1.15, step(vv, 0.3 * (1.0 - u)));
	} else if (des < 2.5) {
		float n = lnz(v * 7.0 + sem * 13.0) * 0.7 + lnz(v * 19.0 + sem * 5.0) * 0.3;
		float corte = (u * 0.85 + idade * 0.9) * (0.35 + 0.9 * n);
		a = step(corte, v) * step(u, 1.0 - idade * 0.6);
		float gume = step(0.8 - idade * 0.3, v);
		c = mix(hue, claro * 1.15, gume);
		c = mix(c, escuro, step(v, corte + 0.08) * (1.0 - gume));
	} else if (des < 3.5) {
		float s = step(fract(u * 7.0 + v * 1.4), 0.5);
		a = step(vv, 1.0);
		c = mix(hue * 0.62, hue * 1.15, s);
		c = mix(c, hue * 0.25, step(0.7, vv));
	} else if (des < 4.5) {
		// fio d'água: contínuo, borda que ondula macia descendo, estria clara no meio; só embaixo se parte em contas
		float ond = 0.8 + 0.2 * sin(u * 37.0 + idade * 9.0 + sem * 6.0) * sin(u * 13.0 - idade * 4.0);
		float contas = mix(1.0, step(fract(u * 22.0 + idade * 5.0 + sem), 0.62), smoothstep(0.72, 0.8, u));
		a = step(vv, ond) * contas;
		c = mix(hue * 0.8, hue, step(vv, ond * 0.65));
		c = mix(c, claro * 1.12, step(vv, 0.22));
	} else if (des < 5.5) {
		// LÂMINA (smear de espada/maça): v = 0 dentro (perto do punho) .. 1 gume; u = 0 cabeça (a arma agora) .. 1 cauda.
		// Meia-lua que afina para a cauda; o lado de dentro se rasga em estrias; gume claro largo na cabeça;
		// corpo no tom do metal com faixa clara; beirada escura do próprio tom do lado de dentro.
		float n = lnz(v * 9.0 + sem * 13.0) * 0.6 + lnz(v * 23.0 + sem * 7.0) * 0.4;
		float corte = pow(u, 1.15) * (0.6 + 0.55 * n) + idade * (0.55 + 0.5 * n);
		float fim = 1.0 - idade * 0.55;
		float estria = step(0.62, lnz(v * 37.0 + sem * 3.0)) * step(v, corte + 0.3) * step(0.2, u);
		a = step(corte, v) * step(u, fim) * (1.0 - estria);
		float gume = step(1.0 - 0.12 * (1.0 - u) * (1.0 - idade) - 0.02, v);
		// corpo em 3 tons de metal (escuro dentro, médio, faixa clara perto do gume) e gume fino quase branco
		c = mix(hue * 0.8, hue, step(0.45, v));
		c = mix(c, mix(hue, claro, 0.55), step(0.8 + 0.12 * u, v));
		c = mix(c, vec3(1.0, 0.97, 0.9) * 1.15, gume);
		c = mix(c, escuro * 1.4, step(v, corte + 0.07) * (1.0 - gume));
#if MODO == 2
		a = step(corte, v) * step(u, fim) * (step(0.55, v) * 0.6 + 0.4) * (1.0 - u);
		c = hue;
#endif
	} else if (des < 6.5) {
		// ÁGUA (corpo do fio de cascata): bordas que ondulam e descem; 3 tons em faixas LONGAS no sentido da queda
		// (escuro nas bordas, corpo, veios claros finos que escorrem); embaixo o fio se parte em contas.
		float ond = 0.82 + 0.18 * sin(u * 23.0 - idade * 9.0 + sem * 6.0) * sin(u * 7.0 + idade * 2.0 + sem);
#if MODO == 1
		// véu: lâmina d'água translúcida, lisa, só com a borda ondulando e uma faixa mais densa no meio
		a = step(vv, ond) * smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.9, 1.0, u));
		c = mix(hue * 0.75, hue * 1.05, step(vv, ond * 0.45));
#else
		float contas = mix(1.0, step(fract(u * 14.0 - idade * 5.0 + sem), 0.62), smoothstep(0.88, 0.93, u));
		a = step(vv, ond) * contas;
		float col = floor(v * 5.0);
		float veio = step(0.58, lnz(u * 5.0 - idade * 7.0 + sem * 9.0 + col * 3.7)) * step(abs(fract(v * 5.0) - 0.5), 0.16) * step(vv, 0.78);
		c = mix(hue * 0.62, hue, step(vv, ond * 0.7));
		c = mix(c, mix(hue, claro, 0.6), veio);
		c = mix(c, claro * 1.12, step(abs(v - 0.32), 0.045) * step(0.45, lnz(u * 3.0 - idade * 6.0 + sem)));
#endif
	} else if (des < 7.5) {
		// FEIXE (luz que desce, sagrada ou da fenda): 3 degraus pelo meio e pela ponta, poeira que sobe
		float corpo = step(vv, 1.0) * 0.18 + step(vv, 0.55) * 0.3 + step(vv, 0.2) * 0.5;
		float ponta = smoothstep(1.0, 0.7, u) * smoothstep(0.0, 0.15, u);
		float po = step(0.985, h21(floor(vec2(u * 60.0 + idade * 9.0, v * 6.0)))) ;
		a = corpo * ponta * (1.0 - idade) + po * (1.0 - idade) * 0.8;
		c = mix(hue, claro, step(vv, 0.2));
#if MODO != 2
		a = step(0.5, a);
#endif
	} else if (des > 8.5 && des < 9.5) {
		// r2b: RAIO fino (aditivo): núcleo quase branco de 1-2 px, corpo ciano que cai suave para a borda;
		// a fita já vem afinando ao longo do galho (largura 1,0 -> 0,2)
		float core = 1.0 - smoothstep(0.12, 0.34, vv);
		float corpo = exp(-vv * vv * 6.0) * (1.0 - smoothstep(0.85, 1.0, vv));
		a = corpo * 0.55 + core * 0.95;
		c = mix(hue, vec3(1.0, 1.0, 0.98), core * 0.85);
	} else if (des > 10.5 && des < 11.5) {
		// r2b: SMEAR macio (véu com alfa liso): v = 0 dentro .. 1 gume; u = 0 cabeça .. 1 cauda.
		// Alfa forte no gume e na cabeça, cai para a cauda e para dentro; a borda de fuga se come por ruído que rola.
		float nz = vnoise(vec2(u * 7.0 - idade * 5.0 + sem * 9.0, v * 2.5 + sem)) * 0.65 + vnoise(vec2(u * 17.0 + sem * 3.0, v * 6.0)) * 0.35;
		float cauda = pow(clamp(1.0 - u, 0.0, 1.0), 1.3);
		float dentro = smoothstep(0.0, 0.75, v);
		float er = smoothstep(u * 0.95 + idade * 0.6 - 0.15, u * 0.95 + idade * 0.6 + 0.05, nz);
		a = cauda * dentro * pow(1.0 - idade, 1.5) * er;
		float gume = smoothstep(0.82, 0.97, v) * (1.0 - u);
		c = mix(hue * 0.85, mix(hue, claro, 0.7), gume);
	} else if (des > 9.5 && des < 10.5) {
		// r2b: halo do raio (aditivo, ~40%): gradiente largo sem borda
		a = exp(-vv * vv * 3.2) * (1.0 - smoothstep(0.8, 1.0, vv)) * 0.4;
		c = hue;
	} else if (des > 11.5 && des < 12.5) {
		// SULCO (deitado no chão, v atravessa): fundo escuro, lábios de terra mais clara, brasas na cor da habilidade
		// no fundo que esfriam na 1ª metade da idade; na 2ª metade o sulco se come das pontas e por ruído
		float n = lnz(u * 31.0 + sem * 13.0) * 0.6 + lnz(u * 83.0 + v * 3.0 + sem * 5.0) * 0.4;
		float borda = 0.86 + 0.14 * lnz(u * 47.0 + sem * 7.0);
		float er = step(clamp(idade * 2.0 - 1.0, 0.0, 1.0) * 1.05, n * 0.9 + 0.05);
		a = step(vv, borda) * er;
		vec3 terra = vec3(0.24, 0.21, 0.18);
		c = mix(terra * 0.12, terra * 0.45, step(0.5, vv));
		c = mix(c, terra * 1.6 + 0.03, step(0.66, vv) * step(vv, borda * 0.92));
		float quente = 1.0 - smoothstep(0.0, 0.5, idade);
		float brasa = quente * step(vv, 0.3) * step(0.5, lnz(u * 46.0 + sem * 9.0));
		c = mix(c, mix(hue, claro, 0.3 + 0.4 * step(vv, 0.12)) * 1.3, brasa);
		c = clarao(c, v_wp, vec3(0.0, 1.0, 0.0));
#if MODO == 2
		// brilho da brasa por cima (o mesmo desenho, aditivo): o sulco lê mesmo no chão escuro
		a = (brasa * 0.9 + quente * (1.0 - smoothstep(0.15, 0.45, vv)) * 0.12) * er;
		c = hue;
#endif
	} else if (des > 12.5 && des < 13.5) {
		// RASGO no ar (aditivo): duas linhas finas que abrem um olho no meio e um núcleo claro; com a idade o rasgo se
		// FECHA das pontas para o meio
		float aberto = pow(max(sin(3.14159265 * u), 0.0), 0.6);
		float lin = 1.0 - smoothstep(0.06, 0.16, abs(vv - 0.62 * aberto));
		float nuc = (1.0 - smoothstep(0.08, 0.2, vv)) * aberto;
		float fecha = step(abs(u - 0.5), 0.5 * (1.0 - idade));
		a = (lin * 0.9 + nuc * 0.8 + step(vv, 0.62 * aberto) * 0.12) * fecha;
		c = mix(hue, vec3(1.0), nuc * 0.8);
	} else {
		// ONDA (frente de choque desenhada no chão ou no ar): faixa grossa na frente, fina atrás, quebrada
		float quebra = step(0.25 + idade * 0.6, lnz(u * 9.0 + sem * 11.0));
		float esp = mix(1.0, 0.25, idade);
		a = step(1.0 - esp, v) * quebra;
		c = mix(hue, mix(hue, claro, 0.45), step(1.0 - esp * 0.3, v));
		c = mix(c, escuro, step(v, 1.0 - esp * 0.75));
	}
	vec4 fg = atmos_k(v_wp, CAMERA_POSITION_WORLD);
#if MODO == 0
	if (a < 0.5) discard;
	ALBEDO = saida(mix(c * br, fg.rgb, fg.a));
#elif MODO == 1
	if (des > 10.5 && des < 11.5) {
		if (a < 0.01) discard;
		ALBEDO = saida(mix(c, fg.rgb, fg.a));
		ALPHA = clamp(a * 0.85 * min(br, 1.0), 0.0, 1.0);
	} else {
		if (a < 0.5) discard;
		ALBEDO = saida(mix(c, fg.rgb, fg.a));
		ALPHA = alfa_veu * clamp(br, 0.0, 1.0);
	}
#else
	if (a < 0.01) discard;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = saida(c * a * min(br, 1.2) * 0.75 * (1.0 - fg.a));
#else
	ALBEDO = saida(c * a * br * (1.0 - fg.a));
#endif
#endif
}
