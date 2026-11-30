// v4, efeitos: PEÇAS 3D baratas das habilidades (cristal de gelo, pedra, flecha), uma MultiMesh por malha.
// Sem luz da cena por pixel: facetado em 3 degraus de N.L com uma chave fixa de cima (a mesma mão chapada das
// partículas), borda clara por fresnel, as 4 luzes de efeito pintadas (luz_fx) e a névoa da caverna.
// Por instância: COLOR = tom (rgb) e brilho (a); INSTANCE_CUSTOM = (idade 0..1 da erosão, semente, aro 0..1 = brilho
// da borda, acende 0..1 = clarão branco do impacto). O decaimento é por EROSÃO com beirada acesa, nunca por alfa.
//   modo 0 CRISTAL: gelo em 3 tons (fundo azul, corpo, faces claras), fio branco nas arestas de silhueta.
//   modo 1 PEDRA:   rocha fria iluminada pelas luzes de efeito (o ouro do Martelo, o azul do raio).
//   modo 2 FLECHA:  cores do vértice (madeira, aço, penas) com o tom da instância.
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform int modo = 0;
varying vec3 wn;
varying vec3 wp;
varying vec3 lp;
varying vec4 v_cust;
varying vec4 v_cor;
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lp = VERTEX;
	v_cust = INSTANCE_CUSTOM;
	v_cor = COLOR;
}
void fragment() {
	float idade = v_cust.x;
	float sem = v_cust.y;
	float aro = v_cust.z;
	float acende = v_cust.w;
	// erosão: o ruído é da peça (local), então ela se come no lugar mesmo girando
	float nz = vnoise3(lp * 5.0 + sem * 17.0) * 0.7 + vnoise3(lp * 13.0 - sem * 5.0) * 0.3;
	float lim = idade * 1.15 - 0.08;
	if (idade > 0.0 && nz < lim) discard;
	float beira = idade > 0.0 ? 1.0 - smoothstep(0.0, 0.07, nz - lim) : 0.0;
	vec3 n = normalize(wn);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	if (dot(n, V) < 0.0) n = -n;
	float fr = 1.0 - clamp(dot(n, V), 0.0, 1.0);
	vec3 L = normalize(vec3(-0.35, 1.0, 0.3));
	float lam = dot(n, L);
	vec3 hue = v_cor.rgb;
	float br = v_cor.a;
	vec3 c;
	if (modo == 0) {
		// gelo: 3 tons chapados por degrau de luz (o tom é saturado aqui: o gelo claro das partículas vira azul de
		// cristal), faces de cima claras sem chegar ao branco, fio claro só na silhueta
		vec3 hz = pow(hue, vec3(2.2));
		vec3 fundo = hz * vec3(0.18, 0.32, 0.6);
		c = mix(fundo, hz * 0.8, step(-0.15, lam));
		c = mix(c, hz * 1.25 + vec3(0.03, 0.06, 0.1), step(0.55, lam));
		c = mix(c, vec3(0.6, 0.86, 1.0), step(0.72, fr) * 0.8);
		c = mix(c, fundo * 0.5, step(0.93, fr));
		// brilho nítido que corre pelas faces (verniz)
		float pisca = step(0.93, h31(floor(wp * 9.0) + floor(sem * 7.0)));
		c = mix(c, vec3(1.0), pisca * step(0.3, lam) * 0.6);
	} else if (modo == 1) {
		// rocha: degraus frios da chave, mais as luzes de efeito (a pedra pega o ouro e o azul das habilidades)
		float k = 0.32 + 0.3 * step(-0.1, lam) + 0.32 * step(0.5, lam);
		c = hue * k;
		c = mix(c, c * 1.35 + 0.02, step(0.55, fr) * 0.6);
		c = mix(c, hue * 0.12, step(0.88, fr));
	} else {
		// flecha: as cores do vértice já vêm multiplicadas pelo tom da instância
		float k = 0.55 + 0.25 * step(-0.1, lam) + 0.25 * step(0.5, lam);
		c = hue * k;
		c = mix(c, hue * 0.25, step(0.86, fr));
	}
	c = clarao(c, wp, n);
	// aro: a borda acende na cor (pedra que levita, cristal carregado)
	c = mix(c, mix(hue, vec3(1.0), 0.45) * 1.4, step(0.5, fr) * aro);
	c = mix(c, vec3(1.0, 0.98, 0.92) * 1.3, acende);
	c = mix(c, mix(hue, vec3(1.0), 0.5) * 1.6, beira);
	c *= max(br, 0.0);
	vec4 fg = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(c, fg.rgb, fg.a));
}
