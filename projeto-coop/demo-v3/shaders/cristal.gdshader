// v4 (cenário): CRISTAL da caverna, o acento de cor das bordas (ciano na Poça e no Ninho, violeta pálido na
// Ruína; nunca magenta, que é a cor do perigo). Faceta chapada em 3 tons pela normal da face (derivada de tela),
// miolo que acende de baixo para a ponta, aresta de fresnel e um pulso lento por cristal. Sem luz real: a luz
// está na pintura (como os cogumelos). COLOR.r = altura relativa no cristal, COLOR.g = semente, COLOR.b = ponta.
shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform vec3 cor : source_color = vec3(0.35, 0.85, 0.9);
uniform float energia = 1.0;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 c = entrada(cor);
	vec3 n = normalize(cross(dFdx(wp), dFdy(wp)));
	if (dot(n, wn) < 0.0) n = -n;
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 L = normalize(vec3(0.35, 1.0, 0.3));
	float face = smoothstep(-0.35, 0.95, dot(n, L));
	float k = mix(face, floor(face * 3.0 + 0.5) / 3.0, 0.7);
	float alt = COLOR.r;
	float pulso = 0.7 + 0.3 * sin(vento.w * 1.3 + COLOR.g * 6.2832);
	vec3 escuro = c * vec3(0.12, 0.14, 0.2);
	vec3 meio = c * 0.5;
	vec3 claro = mix(c, vec3(1.0), 0.4) * 1.1;
	vec3 P = k < 0.5 ? mix(escuro, meio, k * 2.0) : mix(meio, claro, (k - 0.5) * 2.0);
	// miolo: a luz presa sobe pelo cristal e acende a ponta
	P += c * 0.32 * smoothstep(0.15, 1.0, alt) * pulso * energia;
	P = mix(P, mix(c, vec3(1.0), 0.6) * 1.3, COLOR.b * 0.6 * pulso);
	// aresta de fresnel (contorno claro contra a parede escura)
	float fr = pow(1.0 - clamp(dot(n, V), 0.0, 1.0), 2.0);
	P += c * fr * 0.3;
	// o pé enterrado é sujo e escuro
	P *= mix(0.4, 1.0, smoothstep(0.0, 0.3, alt));
	P = clarao(P, wp, n);
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(P, f.rgb, f.a));
}
