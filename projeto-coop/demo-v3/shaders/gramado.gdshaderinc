// v4 GRAMADOS: contrato entre o MAPA DO CHÃO (fase/terreno.gd gerar_mapa, assado no cache), a grama 3D
// (grama.gdshader, malhas de fase/grama.gd) e o leito pintado no chão (chao.gdshader). Mapa RGBA8 na grade de
// 0,5 m do terreno: R = gramado (densidade e altura), G = secura (0 viçosa, 1 palha), B = detritos, A = seixos.
// A raiz da grama e o leito usam a MESMA cor (cor_leito): a lâmina nasce do chão, não de um pé preto.
// Também: a luz pintada como fator afim (c' = c * A + B), para a grama calcular no vertex e só aplicar no
// fragment, e o empurrão dos passos com raio ajustável. Inclua DEPOIS de comum.gdshaderinc.
uniform sampler2D tex_mapa : filter_linear, repeat_disable;
uniform vec4 mapa_ret = vec4(-56.25, -74.25, 0.00843882, 0.01104972);   // xy: canto (centro do texel 0 - 0,25 m); zw: 1/tamanho (m)
uniform float usa_mapa = 0.0;

vec4 mapa_em(vec2 xz) {
	return textureLod(tex_mapa, (xz - mapa_ret.xy) * mapa_ret.zw, 0.0);
}

// cor do leito (e da raiz): verde viçoso ou verde-azulado da caverna em manchas lentas; palha pela secura
const vec3 LEITO_VICOSO = vec3(0.030, 0.068, 0.028);
const vec3 LEITO_AZUL = vec3(0.018, 0.060, 0.048);
const vec3 LEITO_PALHA = vec3(0.062, 0.052, 0.026);
vec3 cor_leito(float seco, vec2 xz) {
	float az = smoothstep(0.42, 0.72, vnoise(xz * 0.085 + 3.7));
	vec3 c = mix(LEITO_VICOSO, LEITO_AZUL, az);
	return mix(c, LEITO_PALHA, smoothstep(0.12, 0.8, seco));
}

// ---- luz pintada em forma afim (as mesmas contas de comum.gdshaderinc: pocas, pocas_frias, clarao)
void luz_afim(inout vec3 A, inout vec3 B, vec3 a, vec3 b) { A *= a; B = B * a + b; }
void pocas_fator(vec3 wp, inout vec3 A, inout vec3 B) {
	float s = poca_k(lq0, wp) + poca_k(lq1, wp) + poca_k(lq2, wp) + poca_k(lq3, wp) + poca_k(lq4, wp)
		+ poca_k(lq5, wp) + poca_k(lq6, wp) + poca_k(lq7, wp) + poca_k(lq8, wp) + poca_k(lq9, wp);
	s = min(s, 1.2);
	vec3 q = vec3(1.0, 0.64, 0.3);
	float fora = mix(0.72, 1.0, clamp(s * 1.4, 0.0, 1.0));
	luz_afim(A, B, fora * (1.0 + q * s * 1.1), q * s * 0.02);
}
void pocas_frias_fator(vec3 wp, inout vec3 A, inout vec3 B) {
	float s = poca_k(lb0, wp) + poca_k(lb1, wp) + poca_k(lb2, wp) + poca_k(lb3, wp);
	s = min(s, 1.0) * lb_cor.a;
	if (s <= 0.0) return;
	float pulso = 0.85 + 0.15 * sin(vento.w * 2.1 + wp.x * 0.3);
	luz_afim(A, B, 1.0 + lb_cor.rgb * s * 1.4 * pulso, lb_cor.rgb * s * 0.012);
}
void clarao_fator(vec3 wp, vec3 n, inout vec3 A, inout vec3 B) {
	vec3 L = luz_fx(wp, n);
	L = L / (1.0 + 0.22 * luma(L));
	luz_afim(A, B, 1.0 + L, L * 0.03);
	if (flash.w <= 0.0) return;
	vec3 d = flash.xyz - wp;
	float r = length(d);
	float k = flash.w * clamp(1.0 - r / 7.0, 0.0, 1.0);
	k *= k * (0.5 + 0.5 * clamp(dot(n, d / max(r, 0.001)), 0.0, 1.0));
	luz_afim(A, B, 1.0 + flash_cor.rgb * k * 0.35, flash_cor.rgb * k * 0.06);
}

// passos dos heróis (lq0..lq3) com raio ajustável: a grama alta abre mais
vec2 desloc_passos_r(vec3 o, float hh, float raio) {
	vec2 d = vec2(0.0);
	for (int i = 0; i < 4; i++) {
		vec4 L = i == 0 ? lq0 : (i == 1 ? lq1 : (i == 2 ? lq2 : lq3));
		if (L.w <= 0.0) continue;
		vec2 rel = o.xz - L.xz;
		float r = length(rel);
		d += rel / max(r, 0.02) * smoothstep(raio, raio * 0.22, r) * 0.12 * hh;
	}
	return d;
}
