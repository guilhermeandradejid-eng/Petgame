// v3 (efeitos): a Corrente foi redesenhada. Galhos de raio desenhados na água (miolo, corpo, beirada escura e faixa
// de brilho) que nascem do ponto do toque e correm até a borda em ~8 quadros, com garfos; a água acende em 3
// degraus a partir do toque; a frente da onda é um anel claro; na antecipação ('carga') anéis se fecham no ponto e
// a água em volta escurece. A forma grande dos galhos é fixa no evento; o tremor fino troca a cada 2 quadros.
// Água de resina com verniz: a única superfície brilhante. Preta, espelhada; reflexo barato (céu pintado da caverna,
// a Coluna, as luzes de herói e o clarão da reação), anéis de chuva e a Corrente correndo em linhas.
shader_type spatial;
render_mode unshaded, shadows_disabled, world_vertex_coords;
#include "res://shaders/comum.gdshaderinc"
uniform float tempo = 0.0;
uniform float corrente = 0.0;      // 0..1: força da Corrente na poça
uniform float corrente_t = 0.0;    // quadros desde o início (as linhas correm em 6 quadros)
uniform vec3 centro = vec3(0.0);
uniform vec2 raio = vec2(4.4, 3.0);
uniform vec3 eletrico : source_color = vec3(0.5, 0.92, 1.0);
uniform vec3 corrente_o = vec3(0.0);
uniform float carga = 0.0;          // 0..1 antecipação
uniform float semente = 0.0;        // tremor fino (troca a cada 2 quadros)
uniform float semente_forma = 0.0;  // forma grande (fixa no evento)
uniform float alcance = 4.0;        // metros
uniform vec4 luz0 = vec4(0.0);     // xyz posição de uma luz quente (vela/geodo), w força
uniform vec4 luz1 = vec4(0.0);
uniform vec3 sol_dir = vec3(0.1, 1.0, 0.25);
// r2 (cenário): cáusticas no fundo raso
uniform sampler2D tex_caustica : filter_linear_mipmap, repeat_enable;
uniform float caustica_k = 0.0;
global uniform float dbg;
varying vec3 wp;
void vertex() { wp = VERTEX; }
float hs1(float x) { return fract(sin(x * 91.3458) * 47453.5453); }
float lnz1(float x) { float i = floor(x); return mix(hs1(i), hs1(i + 1.0), fract(x)); }
float anel(vec2 p, float t, float seed) {
	vec2 cell = floor(p * 2.6);
	vec2 f = fract(p * 2.6) - 0.5;
	float h = h21(cell + seed);
	float ph = fract(t * 0.9 + h);
	vec2 o = (vec2(h21(cell + 3.1), h21(cell + 7.7)) - 0.5) * 0.5;
	float r = length(f - o);
	// r2b: anel de chuva contínuo e fino (1 px medido na própria distância), some por alfa
	float dd = abs(r - ph * 0.32);
	float fw = max(fwidth(r), 1e-4);
	float ring = (1.0 - smoothstep(fw * 0.5, fw * 1.5, dd)) * (1.0 - ph) * step(0.72, h) * 0.6;
	return ring;
}
void fragment() {
	vec2 q = (wp.xz - centro.xz) / raio;
	float rr = length(q);
	float eb = rr + (vnoise(wp.xz * 1.5) - 0.5) * 0.25;
	float borda = smoothstep(1.0, 0.82, eb);
	if (borda < 0.5) discard;
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	// anéis de chuva perturbam a normal
	float rg = anel(wp.xz, tempo, 0.0) + anel(wp.xz + 0.37, tempo * 1.1 + 0.3, 5.0);
	vec3 n = normalize(vec3(dFdx(rg) * -3.0, 1.0, dFdy(rg) * -3.0));
	vec3 r = reflect(-V, n);
	// "céu" refletido: o teto escuro da caverna com um rasgo dourado (a Coluna) e o brilho ciano dos fungos
	vec3 col = vec3(0.006, 0.008, 0.013);
	col += vec3(0.012, 0.022, 0.026) * smoothstep(0.2, 0.9, r.y);
	float sol = pow(clamp(dot(r, normalize(sol_dir)), 0.0, 1.0), 40.0);
	col += vec3(0.95, 0.78, 0.45) * sol * 0.9;
	// luzes quentes dos heróis refletidas (estrias verticais de verniz)
	for (int i = 0; i < 2; i++) {
		vec4 L = i == 0 ? luz0 : luz1;
		if (L.w > 0.0) {
			vec3 m = vec3(L.x, 2.0 * wp.y - L.y, L.z);
			vec3 d = normalize(m - CAMERA_POSITION_WORLD);
			vec3 rd = reflect(-V, n);
			vec3 toL = normalize(m - wp);
			float ang = 1.0 - dot(normalize(vec3(rd.x, 0.0, rd.z)), normalize(vec3(toL.x, 0.0, toL.z)));
			float k = pow(clamp(dot(rd, toL), 0.0, 1.0), 300.0) + smoothstep(0.004, 0.0, ang) * smoothstep(0.7, 0.98, dot(rd, toL)) * 0.5;
			col += vec3(1.0, 0.7, 0.35) * k * L.w * 0.6;
		}
	}
	// v3: os postes de lanterna da guilda (poças lq4..lq9) refletem como estrias quentes na água parada
	for (int i = 0; i < 6; i++) {
		vec4 L = i == 0 ? lq4 : (i == 1 ? lq5 : (i == 2 ? lq6 : (i == 3 ? lq7 : (i == 4 ? lq8 : lq9))));
		if (L.w > 0.0 && L.y > -50.0) {
			vec3 m = vec3(L.x, 2.0 * wp.y - L.y, L.z);
			vec3 rd = reflect(-V, n);
			vec3 toL = normalize(m - wp);
			float ang = 1.0 - dot(normalize(vec3(rd.x, 0.0, rd.z)), normalize(vec3(toL.x, 0.0, toL.z)));
			float k = pow(clamp(dot(rd, toL), 0.0, 1.0), 900.0) * 1.5 + smoothstep(0.0025, 0.0, ang) * smoothstep(0.9, 0.995, dot(rd, toL)) * 0.35;
			col += vec3(1.0, 0.62, 0.28) * k * (0.8 + 0.2 * sin(tempo * 11.0 + float(i) * 2.0));
		}
	}
	// v3: beira rasa (vê-se o fundo de pedra e musgo sob a água) e a linha d'água clara
	float raso = smoothstep(0.66, 0.84, eb);
	vec3 fundo = mix(vec3(0.016, 0.02, 0.016), vec3(0.03, 0.034, 0.026), vnoise(wp.xz * 5.0));
	fundo *= 0.8 + 0.4 * smoothstep(0.55, 0.8, vnoise(wp.xz * 3.0 + tempo * 0.3) * 0.5 + vnoise(wp.xz * 7.0 - tempo * 0.4) * 0.5);
	if (caustica_k > 0.0) {
		float c1 = texture(tex_caustica, wp.xz * 0.55 + vec2(0.03, 0.02) * tempo).r;
		float c2 = texture(tex_caustica, rot2(wp.xz, 1.3) * 0.42 - vec2(0.025, 0.035) * tempo + 0.5).r;
		fundo += vec3(0.16, 0.3, 0.32) * pow(min(c1, c2) * 1.6, 2.0) * 0.08 * caustica_k;
	}
	col = mix(col, col * 0.4 + fundo, raso * 0.85);
	float linha = smoothstep(0.835, 0.85, eb) * (1.0 - smoothstep(0.85, 0.87, eb));
	col += vec3(0.05, 0.06, 0.07) * linha;
	// verniz: fresnel e anéis claros
	float fr = pow(1.0 - clamp(dot(vec3(0, 1, 0), V), 0.0, 1.0), 3.0);
	col += vec3(0.04, 0.05, 0.06) * fr + vec3(0.12, 0.13, 0.15) * rg * 0.5;
	// ---- Corrente (v3)
	vec2 rel = wp.xz - corrente_o.xz;
	float rc = length(rel);
	if (carga > 0.0) {
		col *= 1.0 - 0.35 * carga * smoothstep(3.0, 0.5, rc);
		// r2b: os anéis que se fechavam saíram (o círculo arcano desenhado sob a Maga faz a carga); só um brilho
		// fino que corre pela água em direção ao ponto
		float pxw = max(fwidth(rc), 1e-4);
		float ph = fract(tempo * 1.6);
		float rj = (1.0 - ph) * 2.6;
		float an = (1.0 - smoothstep(pxw * 0.5, pxw * 2.0, abs(rc - rj))) * ph * (1.0 - ph) * 2.0;
		col += eletrico * an * carga * 0.35;
	}
	if (corrente > 0.0) {
		float tt = max(corrente_t, 0.0);
		float reach = alcance * (1.0 - exp(-tt / 3.2));
		float ang = atan(rel.y, rel.x);
		const float N = 7.0;
		float sec = 6.2831853 / N;
		float i0 = floor((ang + 3.14159265) / sec);
		float dmin = 99.0;
		for (int k = -1; k <= 1; k++) {
			float i = mod(i0 + float(k), N);
			float sf = semente_forma + i * 1.7;
			float a0 = (i + 0.5) * sec - 3.14159265 + (h21(vec2(i, semente_forma)) - 0.5) * 0.6;
			float len = reach * (0.6 + 0.4 * h21(vec2(i * 3.0, semente_forma + 1.0)));
			float lat = (lnz1(rc * 1.5 + sf * 11.0) - 0.5) * 0.9 + (lnz1(rc * 5.0 + semente * 3.0 + i) - 0.5) * 0.22;
			float ap = a0 + lat / max(rc, 0.35);
			float da = abs(mod(ang - ap + 3.14159265, 6.2831853) - 3.14159265) * rc;
			float w = 0.05 * pow(clamp(1.0 - rc / max(len, 0.01), 0.0, 1.0), 0.8) * (0.55 + 0.45 * corrente) * smoothstep(0.45, 0.85, rc);
			dmin = min(dmin, da / max(w, 1e-4) + step(len, rc) * 99.0);
			// garfo
			float rf = len * (0.28 + 0.3 * h21(vec2(i, semente_forma + 5.0)));
			float lado = h21(vec2(i, semente_forma + 9.0)) > 0.5 ? 1.0 : -1.0;
			float ap2 = ap + lado * (rc - rf) * 0.55 / max(rc, 0.35) + (lnz1(rc * 6.0 + semente * 5.0 + i * 2.0) - 0.5) * 0.25 / max(rc, 0.35);
			float da2 = abs(mod(ang - ap2 + 3.14159265, 6.2831853) - 3.14159265) * rc;
			float len2 = rf + len * 0.42;
			float w2 = 0.03 * pow(clamp(1.0 - (rc - rf) / max(len2 - rf, 0.01), 0.0, 1.0), 0.7) * (0.55 + 0.45 * corrente);
			dmin = min(dmin, da2 / max(w2, 1e-4) + (step(rc, rf) + step(len2, rc)) * 99.0);
		}
		// a água toma a cor em 3 degraus a partir do toque
		float x = clamp(1.0 - rc / max(reach * 1.1, 0.01), 0.0, 1.0);
		float lit = (step(0.02, x) * 0.35 + step(0.4, x) * 0.3 + step(0.75, x) * 0.35) * corrente;
		col = mix(col, col + eletrico * 0.16, lit);
		// rede fina (cáusticas elétricas), só onde está aceso
		vec2 g = wp.xz * 2.4 + vec2(semente * 0.37, semente * 0.21);
		vec2 gi = floor(g), gf = fract(g);
		float d1 = 9.0, d2 = 9.0;
		for (int y = -1; y <= 1; y++) for (int xx = -1; xx <= 1; xx++) {
			vec2 o = vec2(float(xx), float(y));
			vec2 pt = o + vec2(h21(gi + o), h21(gi + o + 7.0)) - gf;
			float dd = dot(pt, pt);
			if (dd < d1) { d2 = d1; d1 = dd; } else if (dd < d2) { d2 = dd; }
		}
		float rede = step(sqrt(d2) - sqrt(d1), 0.04) * step(0.55, x) * step(dmin, 9.0) * step(0.45, h21(gi + floor(semente * 0.5)));
		col += eletrico * rede * corrente * 0.14;
		// frente da onda: anel claro que corre até a borda
		// r2b: frente fina (afina enquanto corre) com cauda macia para dentro, some em ~10 quadros
		float pxf = max(fwidth(rc), 1e-4);
		float kf = rc - reach;
		float fio = 1.0 - smoothstep(pxf * 0.5, pxf * 1.8, abs(kf + pxf));
		float cauda = smoothstep(-0.35 * exp(-tt / 6.0) - pxf, 0.0, kf) * (1.0 - smoothstep(0.0, pxf * 1.5, kf));
		float frente = (fio * 0.9 + cauda * 0.35) * exp(-tt / 5.0);
		col += (eletrico * 1.2 + 0.08) * frente;
		// galhos: faixa de brilho, beirada escura, corpo e miolo
		col += eletrico * step(dmin, 4.0) * 0.12 * corrente;
		col = mix(col, eletrico * vec3(0.1, 0.18, 0.35), step(dmin, 1.8));
		col = mix(col, eletrico * 1.05, step(dmin, 1.0));
		col = mix(col, vec3(0.92, 1.0, 1.0) * (1.25 + 0.6 * corrente), step(dmin, 0.38));
	}
	col = clarao(col, wp, vec3(0, 1, 0));
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(col, f.rgb, f.a));
	if (dbg > 5.5) ALBEDO = dbg < 6.5 ? vec3(f.a) : (dbg < 7.5 ? vec3(rg) : vec3(sol));
}
