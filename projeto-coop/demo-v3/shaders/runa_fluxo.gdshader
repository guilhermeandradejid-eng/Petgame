// v4 (props): LUZ DE RUNA de Thessimor, pintada (sem luz real). Dois usos:
//  modo 0 = CANALETA: fita no fundo do sulco, da placa (UV.x = 0) até o cofre (UV.x = 1); COLOR.r escolhe o canal
//    (k.x/k.y). Apagada é um sulco escuro com um fio de luz fraco que corre; pisada, a luz enche até 'k' com a frente
//    tremendo e pulsos correndo para o cofre; no fim do tempo da placa, pisca ('pisca' < 1).
//  modo 1 = GLIFO: a runa entalhada no topo da placa (atlas 4x4 de cen_runa: R = traço). Fora do traço, descarta;
//    o traço é um sulco escuro que acende com k.x.
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
#include "res://shaders/comum.gdshaderinc"
uniform sampler2D tex_runa : filter_linear_mipmap, repeat_disable;
uniform vec3 cor : source_color = vec3(0.4, 0.95, 0.9);
uniform vec2 k = vec2(0.0);          // enchimento (0..1) de cada canal / do glifo
uniform vec2 pisca = vec2(1.0);      // multiplicador do brilho (o pisca-pisca do tempo da placa)
uniform float modo = 0.0;
uniform vec2 celula = vec2(0.0);     // modo 1: coluna e linha do glifo no atlas
uniform float base = 0.07;           // brilho do fio apagado
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = entrada(cor);
	vec3 o;
	if (modo < 0.5) {
		float ch = COLOR.r;
		float kk = ch < 0.5 ? k.x : k.y;
		float pk = ch < 0.5 ? pisca.x : pisca.y;
		float u = UV.x;
		float meio = 1.0 - abs(UV.y * 2.0 - 1.0);
		// frente da luz: treme e tem uma cabeça mais clara
		float frente = kk * 1.04 + 0.012 * sin(TIME * 23.0 + u * 30.0);
		float cheio = smoothstep(frente, frente - 0.025, u) * step(0.001, kk);
		float cabeca = smoothstep(0.06, 0.0, abs(u - frente)) * step(0.02, kk) * step(kk, 0.99);
		float pulso = 0.5 + 0.5 * sin(u * 46.0 - TIME * 7.0);
		float fio = base * (0.6 + 0.4 * sin(u * 30.0 - TIME * 1.6)) * smoothstep(0.1, 0.8, meio);
		vec3 fundo = vec3(0.012, 0.014, 0.018) * (0.6 + 0.4 * meio);
		vec3 luz = c * (0.55 + 0.45 * pulso) * (0.55 + 0.75 * meio) * 1.25;
		o = fundo + c * fio + luz * cheio * pk + c * cabeca * 0.9 * meio;
	} else {
		vec2 uv = (celula + clamp(UV, vec2(0.02), vec2(0.98))) * 0.25;
		vec4 t = texture(tex_runa, uv);
		if (t.r < 0.4) {
			discard;
		}
		float kk = k.x * pisca.x;
		vec3 sulco = vec3(0.02, 0.022, 0.026);
		o = mix(sulco + c * base, c * (1.1 + 0.25 * sin(TIME * 5.0)), clamp(kk, 0.0, 1.0));
	}
	vec4 f = atmos_k(wp, CAMERA_POSITION_WORLD);
	ALBEDO = saida(mix(o, f.rgb, f.a * 0.6));
}
