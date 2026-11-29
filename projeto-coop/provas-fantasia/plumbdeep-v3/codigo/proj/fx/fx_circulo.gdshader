// r2b, efeitos: CÍRCULO MÁGICO no chão (decal em grade que acompanha o relevo, aditivo). Substitui os anéis grossos.
// O desenho vem de um atlas de campo de distância (tools/circulos.py): R anel externo de glifos, G geometria
// interna, B linhas finas. Cada camada gira na sua velocidade e sentido. O traço tem espessura constante NA TELA
// (1,5 a 3 px, pela derivada da UV), com núcleo quase branco e borda e brilho na cor do efeito.
//   ENTRADA: o traço se DESENHA (máscara angular por camada, com atraso de fora para dentro e uma ponta brilhante).
//   VIDA: um pulso de energia percorre as linhas; o miolo respira.
//   SAÍDA: erosão por ruído fbm com beirada acesa (nada de fade uniforme).
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, blend_add;
#include "res://shaders/comum.gdshaderinc"
uniform sampler2D atlas : filter_linear, repeat_disable;
uniform vec3 cor : source_color = vec3(0.45, 0.88, 1.0);
uniform vec3 cor2 : source_color = vec3(0.2, 0.45, 1.0);   // tom do brilho largo (mais saturado)
uniform float prog = 1.0;        // 0..1 desenho do traço (entrada)
uniform float apaga = 0.0;       // 0..1 erosão (saída)
uniform float tempo = 0.0;       // segundos (giro e pulso)
uniform vec3 giro = vec3(0.15, -0.08, 0.3);   // rotações por segundo de R, G, B
uniform float forca = 1.0;
uniform float px = 1.6;          // meia-espessura do traço em pixels de tela
uniform float semente = 0.0;
uniform float fundo = 0.06;      // véu de energia no miolo
uniform float alcance = 1.0;     // 0..1: só a parte dentro deste raio aparece (círculo que abre)
uniform float furo = 0.0;        // 0..1: miolo vazio (quando outro selo ocupa o centro)
const float FAIXA = 64.0;
const float TEX = 2048.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec2 gira(vec2 p, float a) { float c = cos(a), s = sin(a); return vec2(c * p.x - s * p.y, s * p.x + c * p.y); }
float fbm(vec2 p) { return vnoise(p) * 0.55 + vnoise(p * 2.1 + 3.7) * 0.3 + vnoise(p * 4.3 - 1.3) * 0.15; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// derivadas ANTES de qualquer discard (depois dele ficam indefinidas no quad de pixels)
	vec2 fw = fwidth(UV);
	if (r > 1.0 || r < furo) discard;
	float ang = atan(p.y, p.x);
	float a01 = fract(ang / 6.2831853 + 0.25);
	// texels do atlas por pixel de tela (espessura constante na tela)
	float tpp = max(length(fw) * TEX * 0.7071, 0.05);
	float hw = px * tpp;
	float lin[3]; float glo[3]; float nuc[3];
	float atraso[3] = float[3](0.0, 0.22, 0.4);
	float gr[3] = float[3](giro.x * tempo * 6.2831853, giro.y * tempo * 6.2831853, giro.z * tempo * 6.2831853);
	for (int i = 0; i < 3; i++) {
		vec2 q = gira(p, gr[i]);
		vec3 tx = texture(atlas, q * 0.5 + 0.5).rgb;
		float d = (i == 0 ? tx.r : (i == 1 ? tx.g : tx.b)) * FAIXA;
		// texels por pixel medidos na própria distância (exato no chão em escorço); o traço tem 'px' pixels
		float tpi = clamp(fwidth(d), 0.05, tpp * 1.5);
		float hwi = px * tpi;
		float l = clamp((hwi - d) / tpi + 0.5, 0.0, 1.0);
		float n = clamp((hwi * 0.45 - d) / tpi + 0.5, 0.0, 1.0);
		float g = exp(-d / (3.0 + 1.5 * tpi)) * 0.6 + exp(-d / (12.0 + 2.0 * tpi)) * 0.1;
		// entrada: cada camada desenha pelo ângulo (sentidos alternados), de fora para dentro
		float pr = clamp((prog - atraso[i]) / (1.0 - atraso[i]), 0.0, 1.0);
		float aa = (i == 1) ? 1.0 - a01 : a01;
		float m = smoothstep(pr + 0.004, pr - 0.004, aa) * step(0.001, pr);
		float ponta = exp(-max(pr - aa, 0.0) * 60.0) * m * step(pr, 0.999) * 2.0;
		// pulso de energia correndo pelas linhas
		float pul = 0.62 + 0.38 * pow(fract(aa * 3.0 - tempo * 1.5 + float(i) * 0.31), 6.0) + 0.25 * pow(fract(r * 2.0 - tempo * 0.8), 8.0);
		lin[i] = l * m * (pul + ponta);
		nuc[i] = n * m * (pul + ponta);
		glo[i] = g * m * (0.7 + 0.3 * pul);
	}
	float L = max(max(lin[0], lin[1]), lin[2]);
	float N = max(max(nuc[0], nuc[1]), nuc[2]);
	float G = max(max(glo[0], glo[1]), glo[2]);
	// véu de energia: gradiente radial fraco, mais forte perto do aro externo e do miolo
	float veu = fundo * (smoothstep(1.0, 0.82, r) * (0.35 + 0.65 * smoothstep(0.55, 0.95, r)) + 0.5 * smoothstep(0.3, 0.0, r)) * smoothstep(0.0, 0.6, prog);
	// saída: erosão por ruído com beirada acesa
	float nz = fbm(p * 6.0 + semente * 13.0);
	float lim = 1.0 - apaga * 1.15;
	float vivo = smoothstep(lim + 0.02, lim - 0.02, nz);
	float beira = (1.0 - smoothstep(0.0, 0.06, abs(nz - lim))) * step(0.001, apaga) * (L + G * 0.6);
	// alcance: o círculo pode abrir do centro
	float alc = smoothstep(alcance + 0.02, alcance - 0.02, r);
	vec3 c = cor2 * G * 0.4 + cor * L * 0.75 + vec3(1.0, 0.98, 0.94) * N * 0.55 + cor2 * veu;
	c *= smoothstep(furo, furo + 0.04, r);
	c += mix(cor, vec3(1.0), 0.5) * beira * 1.2;
	c *= vivo * alc * forca;
	vec4 fg = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(c * (1.0 - fg.a));
}
