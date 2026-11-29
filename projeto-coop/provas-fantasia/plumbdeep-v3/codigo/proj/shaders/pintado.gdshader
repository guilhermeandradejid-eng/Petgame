// pintado (v3): personagens de Plumbdeep. Guache em 3 faixas sob a luz-chave fria de cima (a Coluna) e as luzes
// próprias (vela, geodo, brasa, Corrente), lavagem pintada nos vãos (oclusão assada em UV2.x), luz de aresta nas
// convexas (curvatura em UV2.y), variação de pincel presa ao modelo (UV.x), metal pintado em faixas, poças quentes
// pintadas das lanternas (lq0..9), luz de borda na cor do jogador e flash de golpe. O ambiente pintado vai na
// emissão: no iPhone (Compatibility) o boneco lê igual mesmo sem luz real.
shader_type spatial;
render_mode specular_disabled, world_vertex_coords, cull_back;
#include "res://shaders/comum.gdshaderinc"
uniform float metal = 0.0;
uniform float heroi = 0.0;
uniform vec3 cor_jogador : source_color = vec3(1.0, 0.6, 0.2);
uniform float borda = 0.0;          // luz de borda na cor do jogador (heróis)
uniform float rim_frio = 0.0;       // aresta fria dos bichos do abismo
uniform vec3 cor_rim : source_color = vec3(0.55, 0.72, 0.85);
uniform float flash_k = 0.0;        // flash branco do golpe (1-2 quadros no alvo)
uniform vec3 flash_c : source_color = vec3(1.0, 0.97, 0.9);
uniform float lavagem = 0.6;
uniform float aresta = 0.85;
uniform float amb_k = 0.5;
uniform vec3 amb_cima : source_color = vec3(0.62, 0.7, 0.86);
uniform vec3 amb_baixo : source_color = vec3(0.34, 0.26, 0.3);
uniform float piso = 0.0;           // valor mínimo (o herói nunca afunda no escuro)
uniform float tom = 1.0;
uniform float desbota = 0.0;        // 1: vira primer cinza (desbotar)
uniform vec3 tinta_quente : source_color = vec3(0.16, 0.09, 0.06);
uniform vec3 tinta_fria : source_color = vec3(0.07, 0.08, 0.14);
uniform float real_k = 1.0;         // peso das luzes reais do motor
uniform float luz_propria = 0.0;    // brilho próprio extra (vela no rosto): soma na emissão pela cor assada
varying vec3 wp;
varying vec3 wn;
varying vec3 vP;
void vertex() { wp = VERTEX; wn = NORMAL; }
vec3 satc(vec3 c, float s) { return mix(vec3(luma(c)), c, s); }
void fragment() {
	vec3 base = COLOR.rgb * tom;
	base = satc(base, 1.08);
	float ao = UV2.x;
	float cv = 1.0 - UV2.y;
	vec3 n = normalize(wn);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	float up = smoothstep(0.2, 0.85, n.y);
	// lavagem: tinta da zona nos vãos (sépia nos quentes, azul-negro nos frios)
	float quente = step(base.b, base.r);
	vec3 ink = mix(entrada(tinta_fria), entrada(tinta_quente), quente);
	float w = 1.0 - smoothstep(0.55, 0.97, ao);
	vec3 P = mix(base, ink * 0.6 + base * 0.25, w * lavagem);
	// pincelada presa ao modelo (ruído assado), sem nadar com a animação
	P *= 0.9 + 0.2 * UV.x;
	// metal pintado: degradê de céu e chão pelo reflexo, em faixas
	if (metal > 0.5) {
		vec3 r = reflect(-V, n);
		float t = r.y;
		float b = t > 0.55 ? 1.45 : (t > 0.12 ? 1.05 : (t > -0.3 ? 0.72 : 0.85));
		P = satc(base, 0.85) * b;
		P = mix(P, vec3(0.95, 0.93, 0.86), smoothstep(0.88, 0.94, t) * 0.7);
		P = mix(P, ink * 0.5, w * 0.6);
	}
	// luz de aresta: linha clara nas convexas, mais forte nas de cima
	float ed = smoothstep(0.5, 1.05, cv) * (0.5 + 0.5 * clamp(n.y + 0.4, 0.0, 1.0)) * aresta;
	P = mix(P, satc(P, 0.85) * 1.32 + 0.025, ed * 0.8);
	// desbotar: primer cinza com a lavagem
	P = mix(P, vec3(0.32, 0.31, 0.3) * mix(0.6, 1.0, 1.0 - w), desbota);
	vP = P;
	// ambiente pintado: frio de cima, rebote violeta de baixo, em duas faixas suaves
	float hy = smoothstep(-0.35, 0.55, n.y);
	vec3 amb = mix(entrada(amb_baixo), entrada(amb_cima), hy) * amb_k * mix(0.55, 1.0, ao);
	vec3 em = P * amb;
	// poças quentes pintadas das lanternas (iguais no iPhone e no PC)
	float s = poca_k(lq0, wp) + poca_k(lq1, wp) + poca_k(lq2, wp) + poca_k(lq3, wp) + poca_k(lq4, wp)
		+ poca_k(lq5, wp) + poca_k(lq6, wp) + poca_k(lq7, wp) + poca_k(lq8, wp) + poca_k(lq9, wp);
	s = min(s, 1.2);
	em += P * vec3(1.0, 0.62, 0.3) * s * 0.55;
	// piso de valor nos heróis
	em = max(em, P * piso);
	// luz de borda (cor do jogador nos heróis; fria nos bichos), recortada em faixa
	float fr = 1.0 - clamp(dot(n, V), 0.0, 1.0);
	float rim = smoothstep(0.66, 0.72, fr) * (0.45 + 0.55 * clamp(n.y + 0.5, 0.0, 1.0));
	em += entrada(cor_jogador) * rim * borda * 0.4;
	em = mix(em, entrada(cor_rim) * (0.6 + 0.3 * up), rim * rim_frio * 0.5);
	em += P * luz_propria;
	em = clarao(em, wp, n);
	// flash branco do golpe
	em = mix(em, entrada(flash_c) * 1.6, flash_k);
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(P, vec3(0.0), flash_k) * (1.0 - f.a));
	EMISSION = saida(mix(em, f.rgb, f.a));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	float wrap = nl * 0.5 + 0.5;
	// 3 faixas (sombra, meia-luz, luz) com borda curta: guache, não degradê
	float b = smoothstep(0.47, 0.53, wrap) * 0.55 + smoothstep(0.7, 0.75, wrap) * 0.45;
	float a = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) a = smoothstep(0.25, 0.55, a);
	vec3 L = LIGHT_COLOR / PI * a * real_k;
	DIFFUSE_LIGHT += L * b;
	if (metal > 0.5) {
		vec3 H = normalize(LIGHT + VIEW);
		DIFFUSE_LIGHT += L * step(0.93, dot(NORMAL, H)) * 1.2;
	}
}
