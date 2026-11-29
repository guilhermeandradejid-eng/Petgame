// Olho de botão (heróis v3, da Wickwain): disco de fuligem com aro talhado, furo do botão, brilho pequeno e duro,
// pálpebra de cera na cor da pele. 'feliz' vira fenda curva (abraço no saque), 'dor' vira traço apertado.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, world_vertex_coords;
#include "res://shaders/comum.gdshaderinc"
uniform float abertura = 1.0;
uniform vec2 olhar = vec2(0.0);
uniform float feliz = 0.0;
uniform float dor = 0.0;
uniform vec3 pele : source_color = vec3(0.55, 0.42, 0.33);
uniform vec3 branco : source_color = vec3(0.96, 0.93, 0.85);
uniform float brilho = 1.0;
uniform float luz = 1.0;
// r1: formato do olho por classe (pálpebra de cima cobre ~30%): inclina = queda do canto de fora (Maga caído),
// baixo = pálpebra de baixo sobe (Cavaleiro estreito), amendoa = cantos em ponta (Arqueira), fundo = sombra da
// arcada sobre o olho (Clérigo fundo sob a sobrancelha). lado = +1/-1 para espelhar o canto de fora.
uniform float inclina = 0.0;
uniform float baixo = 0.0;
uniform float amendoa = 0.0;
uniform float fundo = 0.0;
uniform float lado = -1.0;
varying vec3 wp;
void vertex() { wp = VERTEX; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d0 = length(p * vec2(1.0, 0.92));
	if (d0 > 0.97) discard;
	// amêndoa: a altura útil afina nos cantos
	float meia = mix(1.0, pow(max(1.0 - p.x * p.x, 0.0), 0.6), amendoa);
	if (abs(p.y) > meia * 0.97) discard;
	float xo = p.x * lado;     // +1 = canto de fora
	vec3 pl = entrada(pele) * 0.55 * luz;
	if (feliz > 0.5 || dor > 0.5) {
		// fenda: arco (feliz) ou traço reto apertado (dor), na tinta, sobre a pálpebra
		float y = feliz > 0.5 ? (p.y + 0.25 - 0.55 * (1.0 - p.x * p.x)) : (p.y + 0.05 * sign(p.x) * p.x * 3.0);
		vec3 c = abs(y) < 0.2 ? vec3(0.02, 0.015, 0.018) : pl;
		if (abs(y) >= 0.2) discard;
		ALBEDO = saida(c);
	} else {
		float lid = mix(-1.05, 1.0, abertura) - inclina * (xo + 0.2) * 0.6 + amendoa * 0.12 * (1.0 - xo * xo);
		float lid_b = -1.0 + baixo * 1.1 + inclina * xo * 0.15;
		vec2 q = p - olhar * 0.22;
		vec3 c = vec3(0.02, 0.015, 0.018);
		c = mix(c, vec3(0.07, 0.055, 0.05), step(0.78, d0));
		c = mix(c, vec3(0.055, 0.045, 0.05), (1.0 - smoothstep(0.5, 0.56, length(q))) * step(0.42, length(q)) * 0.6);
		c = mix(c, entrada(branco) * 1.1, step(length(q - vec2(-0.28, 0.32)), 0.16 * brilho));
		c = mix(c, entrada(branco) * 0.6, step(length(q - vec2(0.3, -0.34)), 0.07 * brilho));
		if (p.y > lid) discard;
		if (p.y < lid_b) { c = entrada(pele) * 0.45 * luz; }
		if (abs(p.y - lid_b) < 0.09 && baixo > 0.01) c = entrada(pele) * 0.3 * luz;
		// sombra da arcada (olho fundo) e da pálpebra
		c *= 1.0 - fundo * 0.55 * smoothstep(lid - 0.9, lid - 0.1, p.y);
		if (abs(p.y - lid) < 0.17) c = entrada(pele) * mix(0.35, 0.2, fundo) * luz;
		vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
		ALBEDO = saida(mix(c, f.rgb, f.a));
	}
}
