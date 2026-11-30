// Rodada 2 (cenário): GRAMA ESTILIZADA (anime). Lâminas com ponta afilada (geometria, sem recorte por alfa), cor em
// gradiente da raiz para a ponta clara (uv.y^1,5), duas famílias por mancha de mundo (verde-musgo e verde-azulado
// da caverna), nervura clara, oclusão no miolo. O vento é o campo comum: brisa, ondas de rajada que passam (a ponta
// CLAREIA na crista) e a respiração do abismo. Heróis abrem caminho (lq0..lq3) e o golpe sacode com mola (choque).
// v4 (gramados, leito_k = 1): as manchas procedurais de fase/grama.gd (tapete, touceira, alta) trazem a raiz de cada
// lâmina em COLOR.ba. A raiz tem a cor do leito pintado no chão (mesmo mapa, gramado.gdshaderinc); cada lâmina
// balança pela sua raiz; na borda do gramado (R do mapa) e ao longe ela encolhe para dentro do leito (sem estalo);
// pisadas deitam a grama (volta em ~5 s) e golpes cortam (rebrota em ~12 s com a ponta amarelada), pela textura de
// memória tex_pis. A luz pintada (poças quentes e frias, clarões, névoa) é calculada POR VÉRTICE: o fragment só
// pinta gradiente, nervura e crista, barato com a grama cobrindo boa parte da tela no iPhone.
// Sem mapa (Arena, GLB antigas: leito_k = 0, usa_mapa = 0, usa_pis = 0) o movimento é o de antes.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, world_vertex_coords;
#include "res://shaders/comum.gdshaderinc"
#include "res://shaders/gramado.gdshaderinc"
uniform vec3 raiz = vec3(0.010, 0.018, 0.014);
uniform vec3 meio_a = vec3(0.034, 0.072, 0.028);
uniform vec3 ponta_a = vec3(0.140, 0.200, 0.065);
uniform vec3 meio_b = vec3(0.024, 0.062, 0.048);
uniform vec3 ponta_b = vec3(0.085, 0.185, 0.130);
uniform vec3 seca = vec3(0.150, 0.140, 0.080);
uniform float altura = 0.3;        // altura de referência da malha (m), para a dobra (GLB antigas)
uniform float vento_k = 1.0;
uniform float brilho = 1.0;
uniform float nevoa_k = 1.0;
// v4
uniform vec3 meio_palha = vec3(0.060, 0.052, 0.026);
uniform vec3 ponta_palha = vec3(0.240, 0.190, 0.080);
uniform float leito_k = 0.0;       // 1: malhas procedurais (raiz em COLOR.ba) e raiz na cor do leito
uniform float fim = 34.0;          // a grama termina de encolher para dentro do leito a esta distância da câmera (m)
uniform float passo_r = 0.45;      // raio do empurrão dos heróis (m)
uniform float passo_k = 1.0;
uniform float nervura = 1.0;
uniform sampler2D tex_pis : filter_linear, repeat_disable;   // R: pisada, G: corte (código de tempo de fase/grama.gd)
uniform float pis_agora = 0.0;     // código de tempo atual / 255 (0,1 s por código; 0 = nunca)
uniform float usa_pis = 0.0;
varying vec4 v_a;      // luz pintada: fator (rgb); w = altura na lâmina (0 raiz, 1 ponta)
varying vec4 v_b;      // luz pintada: soma (rgb); w = crista do vento
varying vec4 v_nev;    // névoa (rgb, força)
varying vec4 v_pal;    // família (mancha), secura, oclusão do miolo, corte
varying vec4 v_raiz;   // cor da raiz; w = pisada (0..1)
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float hh = UV.y;
	float crista = 0.0;
	float corte = 0.0;
	float kd = 0.0;
	vec4 mp = vec4(1.0, 0.0, 0.0, 0.0);
	vec3 r = o;
	if (leito_k > 0.5) {
		// raiz desta lâmina (COLOR.ba = x, z locais em ±0,8 m)
		r = (MODEL_MATRIX * vec4((COLOR.b - 0.5) * 1.6, 0.0, (COLOR.a - 0.5) * 1.6, 1.0)).xyz;
		if (usa_mapa > 0.5) mp = mapa_em(r.xz);
		// encolhe na borda do gramado e ao longe
		float k = smoothstep(0.22, 0.46, mp.r) * (1.0 - smoothstep(fim - 8.0, fim, distance(r, CAMERA_POSITION_WORLD)));
		vec2 deita = vec2(0.0);
		if (usa_pis > 0.5) {
			vec2 uvp = (r.xz - mapa_ret.xy) * mapa_ret.zw;
			vec2 cp = textureLod(tex_pis, uvp, 0.0).rg;
			kd = 1.0 - smoothstep(0.4, 5.0, (pis_agora - cp.r) * 25.5);      // pisada: volta em ~5 s
			corte = 1.0 - smoothstep(2.0, 12.0, (pis_agora - cp.g) * 25.5);   // corte: rebrota em ~12 s
			if (kd > 0.02 && hh > 0.001) {
				// deita para longe do rastro mais novo (gradiente do código)
				float cx = textureLod(tex_pis, uvp + vec2(mapa_ret.z * 0.6, 0.0), 0.0).r;
				float cz = textureLod(tex_pis, uvp + vec2(0.0, mapa_ret.w * 0.6), 0.0).r;
				deita = vec2(cp.r - cx, cp.r - cz);
			}
		}
		if (hh > 0.001) {
			vec3 rel = (VERTEX - r) * k * (1.0 - 0.75 * corte);
			rel.y *= 1.0 - 0.7 * kd;
			float hv = max(rel.y, 0.0);                    // altura deste vértice sobre a raiz (m)
			float H = hv / max(hh, 0.05);                  // altura da lâmina
			vec3 vf = vento_campo(r.xz);
			crista = vf.z;
			vec2 dx = vf.xy * hv * hh * 0.9 * vento_k;
			// tremor fino por lâmina (cada uma no seu ritmo)
			float ph = COLOR.r * 6.283 + dot(r.xz, vec2(1.7, 2.3));
			dx += vec2(sin(vento.w * 5.3 + ph), cos(vento.w * 4.7 + ph * 1.3)) * 0.05 * hv * hh * vento_k;
			if (kd > 0.02) {
				vec2 dd = length(deita) > 1e-4 ? normalize(deita) : normalize(rel.xz + vec2(1e-3, 0.0));
				dx += dd * kd * hv * 1.5;
			}
			// a lâmina deita sem esticar: o deslocamento tem teto e a altura cai para manter o comprimento
			float ld = length(dx);
			dx *= min(1.0, hv * mix(0.85, 0.97, kd) / max(ld, 1e-4));
			VERTEX = r + rel;
			VERTEX.xz += dx;
			VERTEX.y -= hv - sqrt(max(hv * hv - dot(dx, dx), 0.0));
			VERTEX += desloc_choque(r, hh, H * 2.2);
			vec2 ps = desloc_passos_r(r, hh, passo_r) * H * 5.0 * passo_k;
			VERTEX.xz += ps;
			VERTEX.y -= length(ps) * 0.8 * hh;
		}
	} else {
		// touceiras GLB (Arena): o movimento de antes, pela origem da instância
		float s = length(MODEL_MATRIX[1].xyz);
		float alt = altura * s;
		vec3 vf = vento_campo(o.xz);
		crista = vf.z;
		vec2 dx = vf.xy * hh * hh * alt * vento_k * 0.9;
		float ph = COLOR.r * 6.283 + dot(o.xz, vec2(1.7, 2.3));
		dx += vec2(sin(vento.w * 5.3 + ph), cos(vento.w * 4.7 + ph * 1.3)) * 0.012 * hh * hh * s * vento_k;
		VERTEX.xz += dx;
		VERTEX.y -= length(dx) * 0.45 * hh;
		VERTEX += desloc_choque(o, hh, alt * 2.2);
		vec2 ps = desloc_passos(o, hh) * hh * alt * 5.0;
		VERTEX.xz += ps;
		VERTEX.y -= length(ps) * 0.8 * hh;
	}
	// luz pintada por vértice (c' = c * A + B) e névoa
	vec3 A = vec3(1.0), B = vec3(0.0);
	pocas_fator(VERTEX, A, B);
	pocas_frias_fator(VERTEX, A, B);
	clarao_fator(VERTEX, vec3(0.0, 1.0, 0.0), A, B);
	v_a = vec4(A, hh);
	v_b = vec4(B, crista);
	vec4 f = atmos_k(VERTEX, CAMERA_POSITION_WORLD);
	f.a *= nevoa_k;
	v_nev = f;
	v_pal = vec4(vnoise(r.xz * 0.18) * 0.65 + vnoise(r.xz * 0.6 + 5.0) * 0.35, mp.g, UV2.x, corte);
	v_raiz = vec4(leito_k > 0.5 ? cor_leito(mp.g, r.xz) * 0.8 : raiz, kd);
}
void fragment() {
	float t = v_a.w;
	float g = pow(t, 1.5);
	float fam = smoothstep(0.5, 0.72, v_pal.x);
	vec3 meio = mix(meio_a, meio_b, fam);
	vec3 ponta = mix(ponta_a, ponta_b, fam);
	// secura do mapa (palha) e pontas secas em algumas lâminas; o corte amarela a ponta até rebrotar
	float sec = smoothstep(0.15, 0.85, v_pal.y) * leito_k;
	meio = mix(meio, meio_palha, sec);
	ponta = mix(ponta, ponta_palha, sec);
	ponta = mix(ponta, seca * 1.15, max(step(0.86, COLOR.g) * 0.7, v_pal.w));
	meio = mix(meio, seca * 0.6, v_pal.w * 0.6);
	// (gramado: o meio clareia mais cedo, para a lâmina inteira ler no tapete e não só a pontinha)
	float t0 = mix(0.35, 0.28, leito_k);
	vec3 c = t < t0 ? mix(v_raiz.rgb, meio, t / t0) : mix(meio, ponta, mix((g - 0.2) / 0.8, (t - t0) / (1.0 - t0), leito_k));
	c *= 0.82 + 0.36 * COLOR.r;
	// nervura clara no meio da lâmina (no iPhone, a 60% da resolução, vira ruído: desligada)
	float nerv = 1.0 - abs(UV.x * 2.0 - 1.0);
	c *= 1.0 + (0.24 * smoothstep(0.55, 0.95, nerv) - 0.14) * nervura;
	// oclusão: pé (contato; no gramado o leito já é a sombra) e miolo da touceira
	c *= mix(mix(0.6, 0.9, leito_k), 1.0, smoothstep(0.0, 0.2, t));
	c *= mix(0.78, 1.0, 1.0 - v_pal.z * (1.0 - t));
	// rastro: a grama deitada mostra o lado de baixo, mais escuro
	c *= 1.0 - 0.32 * v_raiz.w * smoothstep(0.1, 0.6, t);
	// a crista da rajada passa clareando as pontas (o 'brilho do vento' da grama de anime)
	c += ponta * v_b.w * g * mix(0.55, 0.8, leito_k) * brilho;
	// luz de cima: as pontas pegam a chave fria
	c *= mix(vec3(1.0), vec3(1.05, 1.1, 1.18), g);
	c = c * v_a.rgb + v_b.rgb;
	ALBEDO = saida(mix(c, v_nev.rgb, v_nev.a));
}
