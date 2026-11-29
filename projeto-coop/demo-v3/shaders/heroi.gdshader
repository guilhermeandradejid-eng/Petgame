// heroi (v3c): personagem PINTADO e FOSCO. Atlas pintado por código (albedo, ORM, máscara, normal) sob uma luz
// estilizada. Revisão v3c depois do retorno "cabelos e reflexos de metal e pele parecem plastificados":
//  - METAL pintado à mão: corpo fosco e escurecido; brilho estreito e nítido SÓ nas quinas e rebites (curvatura em
//    tela), riscos (rugosidade pintada) quebrando o reflexo; reflexo de ambiente fraco, frio e chapado.
//  - PELE sem brilho geral: rampa difusa larga (wrap) com terminador quente discreto (falso subsurface) e só um
//    toque mínimo de brilho nos altos (nariz, bochecha, lábio: onde a normal encara a luz e a câmera).
//  - CABELO E BARBA (máscara G = 0.5): sem mancha lisa; faixa anisotrópica suave (Kajiya-Kay) que corre ao longo dos
//    fios (direção de caimento), sulcos escuros entre mechas vindos da pintura e do normal map.
//  - LUZES LOCAIS (lanterna do cinto, poças quentes): atenuadas quando vêm DE BAIXO e dessaturadas um pouco, para o
//    queixo não estourar em laranja; a lanterna pintada é mais baixa e mais curta.
// A cor do jogador só entra no acento (máscara R) e na luz de borda.
shader_type spatial;
render_mode cull_back, depth_draw_opaque;
#include "res://shaders/comum.gdshaderinc"
uniform sampler2D tex_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_mascara : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 cor_jogador : source_color = vec3(1.0, 0.6, 0.2);
uniform float normal_k = 0.7;
uniform float flash_k = 0.0;
uniform vec3 flash_c : source_color = vec3(1.0, 0.97, 0.9);
uniform vec3 amb_cima : source_color = vec3(0.42, 0.5, 0.66);
uniform vec3 amb_baixo : source_color = vec3(0.2, 0.15, 0.15);
uniform float amb_k = 0.5;
uniform float borda = 1.0;
uniform vec3 borda_cor : source_color = vec3(0.0);   // (0,0,0) = usa a cor do jogador; inimigos: aresta fria
uniform float borda_px = 0.6;
uniform vec3 lanterna_pos = vec3(0.0, -99.0, 0.0);
uniform vec3 lanterna_cor : source_color = vec3(1.0, 0.66, 0.36);
uniform float lanterna_k = 0.0;
uniform float lanterna_r = 0.5;
uniform float emis_k = 1.0;
uniform vec3 emis_cor : source_color = vec3(1.0, 0.78, 0.45);
uniform float real_k = 1.0;
uniform float desbota = 0.0;
uniform float spec_k = 1.0;
uniform float valor = 1.0;      // multiplica o albedo (inimigos: corpo escuro que se destaca do chão claro)
uniform float quina_k = 1.0;
varying vec3 wp;
varying vec3 wn;
varying float v_pele;
varying float v_cab;
varying float v_sheen;
varying float v_metal;
varying float v_rough;
varying float v_quina;
varying vec3 v_alb;
varying vec3 v_cima;
float poca_s(vec4 L, vec3 p) {
	if (L.w <= 0.0) return 0.0;
	float x = clamp(1.0 - length((p - L.xyz) * vec3(1.0, 1.6, 1.0)) / L.w, 0.0, 1.0);
	return x * x * (3.0 - 2.0 * x) * 0.9;
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 alb = entrada(texture(tex_albedo, UV).rgb) * valor;
	vec3 orm = texture(tex_orm, UV).rgb;
	vec4 mk = texture(tex_mascara, UV);
	// acento: a cor do jogador tinge o pano claro guardando o valor pintado
	float L0 = luma(alb);
	vec3 cj = entrada(cor_jogador);
	vec3 tint = cj * (0.35 + 1.25 * L0);
	alb = mix(alb, tint, mk.r);
	float metal = orm.b;
	float ao = orm.r;
	// máscara G: 1 = pele, 0.5 = cabelo/barba (v3c)
	float pele = smoothstep(0.72, 0.9, mk.g);
	float cab = smoothstep(0.3, 0.42, mk.g) * (1.0 - smoothstep(0.58, 0.7, mk.g));
	alb *= mix(1.0, 0.86, cab);   // cabelo claro não vira papel-alumínio
	v_pele = pele; v_cab = cab; v_sheen = mk.b; v_metal = metal; v_rough = orm.g;
	NORMAL_MAP = texture(tex_normal, UV).rgb;
	// r1: pele quase sem normal de alta frequência (nada de casca de laranja); metal e costuras com mais relevo
	NORMAL_MAP_DEPTH = normal_k * (1.0 + 0.15 * cab + 0.25 * metal) * mix(1.0, 0.14, pele);
	vec3 n = normalize(wn);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	// quinas em tela: a normal geométrica gira rápido por metro (aro, rebite, borda de placa)
	float cv = length(fwidth(n)) / max(length(fwidth(wp)), 1e-5);
	v_quina = smoothstep(25.0, 80.0, cv) * quina_k;
	// direção de caimento do cabelo (para baixo, no plano da superfície), em espaço de vista
	v_cima = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	// difuso do metal escurece (a cor dele vem do reflexo pintado e do brilho de quina)
	vec3 dif = alb * (1.0 - 0.6 * metal);
	v_alb = alb;
	// ambiente pintado: frio de cima, rebote quente-escuro de baixo; oclusão assada (mais forte entre mechas)
	float hy = smoothstep(-0.5, 0.7, n.y);
	float aok = mix(0.3, 1.0, ao) * mix(1.0, 0.8, cab);
	vec3 amb = mix(entrada(amb_baixo), entrada(amb_cima), hy) * amb_k * aok;
	vec3 em = dif * amb;
	// reflexo de ambiente no metal: fraco, frio e chapado (2 tons), mais vivo só nas quinas
	vec3 r = reflect(-V, n);
	float ry = smoothstep(-0.1, 0.25, r.y);
	vec3 env = mix(vec3(0.05, 0.05, 0.06), vec3(0.2, 0.23, 0.28), ry);
	em += mix(alb, vec3(luma(alb)), 0.3) * env * metal * amb_k * (0.35 + 0.65 * v_quina) * mix(0.4, 1.0, ao) * (1.0 - 0.5 * orm.g);
	// lanterna do cinto (pintada; igual no iPhone e no PC): poça quente curta, mais fraca de baixo para cima
	if (lanterna_k > 0.0) {
		vec3 dl = lanterna_pos - wp;
		float dd = length(dl);
		float fall = pow(clamp(1.0 - dd / lanterna_r, 0.0, 1.0), 2.0);
		vec3 ld = dl / max(dd, 1e-4);
		float nl = clamp(dot(n, ld) * 0.6 + 0.4, 0.0, 1.0);
		float de_baixo = mix(0.4, 1.0, smoothstep(-0.7, 0.1, ld.y));
		em += dif * entrada(lanterna_cor) * lanterna_k * fall * nl * de_baixo * mix(1.0, 0.55, pele);
	}
	// poças quentes do mundo (postes, guincho) e clarão de reação/efeitos
	// r1: no personagem a poça de luz é CONTÍNUA (os degraus de pincel do chão faziam faixas no rosto)
	float s = poca_s(lq0, wp) + poca_s(lq1, wp) + poca_s(lq2, wp) + poca_s(lq3, wp) + poca_s(lq4, wp)
		+ poca_s(lq5, wp) + poca_s(lq6, wp) + poca_s(lq7, wp) + poca_s(lq8, wp) + poca_s(lq9, wp);
	em += dif * vec3(1.0, 0.7, 0.42) * min(s, 1.2) * 0.38;
	em = clarao(em, wp, n);
	// luz de borda (recortada, mais forte no alto): cor do jogador nos heróis, aresta fria nos inimigos
	float fr = 1.0 - clamp(dot(n, V), 0.0, 1.0);
	float rim = smoothstep(0.62, 0.8, fr) * (0.35 + 0.65 * clamp(n.y + 0.4, 0.0, 1.0)) * (1.0 - cab) * mix(1.0, 0.55, pele);   // r2b: cabelo sem rim   // r1: rim no cabelo <= 0,15 e fraco na pele
	vec3 bc = dot(borda_cor, vec3(1.0)) > 0.001 ? entrada(borda_cor) : cj;
	em += bc * rim * borda * 0.3;
	// emissão (vidro da lanterna, cristal)
	em += alb * entrada(emis_cor) * mk.a * emis_k * 2.2;
	em = mix(em, vec3(luma(em)) * 0.6, desbota);
	// r1: HIT FLASH que guarda a forma: o albedo vai 55% para o branco-quente (a luz e a sombra continuam valendo),
	// mais um lambert fixo de cima-frente e uma borda quente de ~2 px. Nunca vira silhueta branca chapada.
	vec3 hf = vec3(1.0, 0.85, 0.6);
	float lam = smoothstep(0.1, 0.9, dot(n, normalize(vec3(-0.35, 1.0, 0.25))));
	float rim2 = smoothstep(0.62, 0.8, fr);
	em += (dif * 0.55 * (0.3 + 0.7 * lam) + hf * (lam * 0.09 + rim2 * 0.16)) * flash_k;
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(dif * (1.0 - f.a));
	EMISSION = saida(mix(em, f.rgb, f.a));
	AO = ao;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}
void light() {
	vec3 N = NORMAL;
	float nl = dot(N, LIGHT);
	float a = ATTENUATION;
	vec3 Lc = LIGHT_COLOR / PI * a * real_k;
	if (!LIGHT_IS_DIRECTIONAL) {
		// luzes locais: de baixo para cima perdem força (não estouram o queixo) e são um pouco dessaturadas
		float de_baixo = mix(0.35, 1.0, smoothstep(-0.45, 0.2, (INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).y));
		Lc = mix(vec3(dot(Lc, vec3(0.3333))), Lc, 0.7) * de_baixo;
	}
	// rampa pintada: meia-sombra larga e macia; pele e cabelo com wrap maior (luz entra pela borda)
	float w = 0.12 + 0.1 * v_cab;
	float ramp = smoothstep(-w, 0.28, nl) * 0.75 + smoothstep(0.28, 0.85, nl) * 0.25;
	// pele: rampa contínua e larga (sem platôs que leem como brilho) e a luz fria "entra" quente (pele absorve azul)
	// r2b: pele em RAMPA DE 3 TONS com fronteira macia (smoothstep de 0,08): a forma do rosto vem da luz da cena,
	// não de luz pintada na textura (que manchava de laranja)
	float ramp_p = 0.2 + 0.38 * smoothstep(-0.28, -0.04, nl) + 0.42 * smoothstep(0.22, 0.52, nl);
	ramp = mix(ramp, ramp_p, v_pele);
	// r1: cabelo em 3 tons pintados (sombra fria, médio, alto), degraus macios; nada de brilho que segue a luz
	float ramp_c = 0.12 + 0.43 * smoothstep(-0.18, -0.06, nl) + 0.45 * smoothstep(0.38, 0.5, nl);
	ramp = mix(ramp, ramp_c, v_cab);
	// terminador quente na pele (falso subsurface), discreto
	float term = (smoothstep(-0.35, 0.0, nl) - smoothstep(0.0, 0.45, nl)) * v_pele;
	vec3 dl = Lc * mix(vec3(1.0), vec3(1.0, 0.9, 0.8), v_pele) * ramp + Lc * vec3(0.17, 0.06, 0.03) * term;
	// brilho de borda do tecido (fuzz)
	float fv = 1.0 - clamp(dot(N, VIEW), 0.0, 1.0);
	dl += Lc * v_sheen * pow(fv, 3.0) * smoothstep(-0.2, 0.4, nl) * 0.4;
	// r1: a pele nunca passa de 0,9 do albedo (a careca do Clérigo não estoura sob a lanterna)
	DIFFUSE_LIGHT = mix(DIFFUSE_LIGHT + dl, min(DIFFUSE_LIGHT + dl, vec3(0.9 - 0.12 * v_cab)), max(v_pele, v_cab));
	// r2b: luz de BORDA da chave fria (lado aceso, mais forte de cima): separa o herói do fundo escuro; sem cabelo
	if (LIGHT_IS_DIRECTIONAL) {
		float fv2 = 1.0 - clamp(dot(N, VIEW), 0.0, 1.0);
		float rk = pow(fv2, 3.0) * smoothstep(-0.05, 0.45, nl) * (1.0 - v_cab) * mix(1.0, 0.6, v_pele);
		DIFFUSE_LIGHT += Lc * vec3(0.75, 0.88, 1.0) * rk * 0.55 / max(luma(v_alb), 0.12) * 0.35;
	}
	// especular estilizado por material
	vec3 H = normalize(LIGHT + VIEW);
	float nh = max(dot(N, H), 0.0);
	float lit = smoothstep(0.0, 0.25, nl);
	vec3 spec = vec3(0.0);
	// metal: núcleo estreito e recortado, quase todo nas quinas; o corpo só um brilho fosco e baixo
	float riscos = 1.0 - 0.65 * smoothstep(0.35, 0.6, v_rough);
	float core = smoothstep(0.45, 0.8, pow(nh, 70.0));
	float fosco = pow(nh, 8.0) * 0.06 * (1.0 - smoothstep(0.5, 0.75, v_rough));
	spec += mix(v_alb, vec3(0.85, 0.88, 0.92), 0.35) * (core * v_quina * 0.5 + fosco) * v_metal * riscos;
	// cabelo e barba: faixa anisotrópica suave ao longo dos fios (Kajiya-Kay com o caimento para baixo)
	vec3 T = normalize(v_cima - N * dot(v_cima, N));
	float th = dot(T, H);
	float sinth = sqrt(max(1.0 - th * th, 0.0));
	float faixa = pow(sinth, 48.0) * smoothstep(-0.1, 0.5, nl);
	// r1: cabelo SEM especular (o brilho de mecha está pintado no albedo)
	// pele: só um toque nos altos que encaram luz e câmera (nariz, bochecha, lábio)
	float alto = smoothstep(0.55, 0.85, dot(N, VIEW));
	spec += vec3(1.0, 0.9, 0.85) * pow(nh, 40.0) * v_pele * alto * 0.02;
	// couro e madeira: brilho largo e fraco; tecido nada
	float nm = (1.0 - v_metal) * (1.0 - v_pele) * (1.0 - v_cab) * (1.0 - v_sheen);
	spec += vec3(pow(nh, 14.0) * 0.05 * (1.0 - v_rough) * nm);
	SPECULAR_LIGHT += Lc * spec * lit * spec_k * PI;
}
