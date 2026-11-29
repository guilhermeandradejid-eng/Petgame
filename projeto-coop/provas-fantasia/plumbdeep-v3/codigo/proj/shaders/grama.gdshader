// Rodada 2 (cenário): GRAMA ESTILIZADA (anime). Touceiras de lâminas curvas com ponta afilada (geometria, sem
// recorte por alfa). Cor em gradiente da raiz escura para a ponta clara (uv.y^1,5), variação por mancha de mundo
// (duas famílias: verde-musgo e verde-azulado da caverna), nervura clara no meio da lâmina, oclusão na base
// (sombra de contato macia: -40% no pé) e no miolo da touceira. O vento é o campo comum: brisa, ondas de rajada
// que passam (a ponta CLAREIA na crista) e a respiração do abismo. Heróis abrem caminho (lq0..lq3) e o golpe
// achata e sacode com mola (choque). Luz pintada: chave fria de cima, poças quentes, poças frias dos cogumelos.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, world_vertex_coords;
#include "res://shaders/comum.gdshaderinc"
uniform vec3 raiz = vec3(0.010, 0.018, 0.014);
uniform vec3 meio_a = vec3(0.034, 0.072, 0.028);
uniform vec3 ponta_a = vec3(0.140, 0.200, 0.065);
uniform vec3 meio_b = vec3(0.024, 0.062, 0.048);
uniform vec3 ponta_b = vec3(0.085, 0.185, 0.130);
uniform vec3 seca = vec3(0.150, 0.140, 0.080);
uniform float altura = 0.3;        // altura de referência da malha (m), para a dobra
uniform float vento_k = 1.0;
uniform float brilho = 1.0;
uniform float nevoa_k = 1.0;
varying vec3 wp;
varying float hh;
varying float crista;
varying float mancha;
varying float ao_c;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[1].xyz);
	hh = UV.y;
	float alt = altura * s;
	vec3 vf = vento_campo(o.xz);
	crista = vf.z;
	float dobra = hh * hh * alt * vento_k;
	vec2 dx = vf.xy * dobra * 0.9;
	// tremor fino por lâmina (cada uma no seu ritmo)
	float ph = COLOR.r * 6.283 + dot(o.xz, vec2(1.7, 2.3));
	dx += vec2(sin(vento.w * 5.3 + ph), cos(vento.w * 4.7 + ph * 1.3)) * 0.012 * hh * hh * s * vento_k;
	VERTEX.xz += dx;
	VERTEX.y -= length(dx) * 0.45 * hh;     // a lâmina deita em vez de esticar
	VERTEX += desloc_choque(o, hh, alt * 2.2);
	vec2 ps = desloc_passos(o, hh) * hh * alt * 5.0;
	VERTEX.xz += ps;
	VERTEX.y -= length(ps) * 0.8 * hh;
	wp = VERTEX;
	mancha = vnoise(o.xz * 0.18) * 0.65 + vnoise(o.xz * 0.6 + 5.0) * 0.35;
	ao_c = UV2.x;
}
void fragment() {
	float t = hh;
	float g = pow(t, 1.5);
	float fam = smoothstep(0.5, 0.72, mancha);
	vec3 meio = mix(meio_a, meio_b, fam);
	vec3 ponta = mix(ponta_a, ponta_b, fam);
	// pontas secas em algumas lâminas (variação por lâmina, não por pixel)
	ponta = mix(ponta, seca, step(0.86, COLOR.g) * 0.7);
	vec3 c = t < 0.35 ? mix(raiz, meio, t / 0.35) : mix(meio, ponta, (g - 0.2) / 0.8);
	c *= 0.82 + 0.36 * COLOR.r;
	// nervura clara no meio da lâmina
	float nerv = 1.0 - abs(UV.x * 2.0 - 1.0);
	c *= 0.86 + 0.24 * smoothstep(0.55, 0.95, nerv);
	// oclusão: pé da touceira (contato) e miolo
	c *= mix(0.6, 1.0, smoothstep(0.0, 0.2, t));
	c *= mix(0.78, 1.0, 1.0 - ao_c * (1.0 - t));
	// a crista da rajada passa clareando as pontas (o 'brilho do vento' da grama de anime)
	c += ponta * crista * g * 0.55 * brilho;
	// luz de cima: as pontas pegam a chave fria
	c *= mix(vec3(1.0), vec3(1.05, 1.1, 1.18), g);
	c = pocas(c, wp, 1.0);
	c = pocas_frias(c, wp);
	c = clarao(c, wp, vec3(0.0, 1.0, 0.0));
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	f.a *= nevoa_k;
	ALBEDO = saida(mix(c, f.rgb, f.a));
}
