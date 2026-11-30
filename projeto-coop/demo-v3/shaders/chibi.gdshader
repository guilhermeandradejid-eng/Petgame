shader_type spatial;
// Personagem chibi low poly: o atlas pintado carrega o volume (luz e sombra pintadas); a luz da cena só modula.
// Barato e igual no Compatibility (WebGL2/iPhone) e no Forward+: 1 textura, sem normal map, sem especular.
// COLOR do vértice: r = rosto (troca de quadro de expressão por deslocamento de UV), g = acento (cor do jogador),
// b = emissivo (vidro da lanterna, cristal).
render_mode cull_back, specular_disabled, ambient_light_disabled;

uniform sampler2D tex_albedo : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 cor_jogador : source_color = vec4(0.94, 0.63, 0.19, 1.0);
uniform float acento_k = 1.15;
uniform vec4 emis_cor : source_color = vec4(1.0, 0.85, 0.55, 1.0);
uniform float emis_k = 1.6;
uniform float base_k = 0.78;          // parte "sem luz" (a pintura aparece mesmo no escuro da caverna)
uniform float luz_k = 0.42;           // quanto as luzes da cena somam (wrap suave, sem terminador duro)
uniform float wrap = 0.6;
uniform vec4 amb_cima : source_color = vec4(0.82, 0.86, 1.0, 1.0);
uniform vec4 amb_baixo : source_color = vec4(0.62, 0.56, 0.66, 1.0);
uniform float rim_k = 0.32;
uniform vec4 rim_cor : source_color = vec4(0.72, 0.84, 1.0, 1.0);
uniform float flash_k = 0.0;
uniform float rosto = 0.0;            // 0 neutro, 1 pisca, 2 bravo/grito, 3 dor
uniform float rosto_du = 0.25;
uniform float valor = 1.0;
uniform vec3 lanterna_pos = vec3(0.0, -100.0, 0.0);
uniform float lanterna_k = 0.0;
uniform vec4 lanterna_cor : source_color = vec4(1.0, 0.7, 0.4, 1.0);
// opcional (desligado por padrão, não muda nada se não for usado): brilho do cabelo que escorrega com a luz.
// tex_anel = <nome>_anel.png (máscara do anel pintado no bloco de cabelo do atlas); lido em UV + (0, N.H * anel_desloc).
uniform sampler2D tex_anel : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float anel_k = 0.0;
uniform float anel_desloc = 0.06;
uniform vec4 anel_cor : source_color = vec4(1.0, 0.97, 0.9, 1.0);

varying vec3 v_flags;
varying vec3 v_wpos;
varying vec3 v_wn;

void vertex() {
	v_flags = COLOR.rgb;
	UV.x += step(0.5, COLOR.r) * floor(rosto + 0.5) * rosto_du;
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 a = texture(tex_albedo, UV).rgb * valor;
	float lum = dot(a, vec3(0.299, 0.587, 0.114));
	a = mix(a, lum * cor_jogador.rgb * acento_k * 1.25, v_flags.g);
	float cima = v_wn.y * 0.5 + 0.5;
	vec3 amb = mix(amb_baixo.rgb, amb_cima.rgb, cima);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 e = a * amb * base_k;
	e += rim_cor.rgb * fres * rim_k * (0.4 + 0.6 * cima);
	e += emis_cor.rgb * emis_k * v_flags.b * (0.7 + 0.3 * lum);
	// lanterna pintada (iPhone sem luzes pontuais): aquece o próprio herói perto do cinto
	float dl = length(v_wpos - lanterna_pos);
	e += a * lanterna_cor.rgb * lanterna_k * clamp(1.0 - dl / 0.55, 0.0, 1.0);
	ALBEDO = a * luz_k;
	EMISSION = mix(e, vec3(1.0), flash_k);
	ALBEDO = mix(ALBEDO, vec3(0.0), flash_k);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float w = clamp((ndl + wrap) / (1.0 + wrap), 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * w / PI;
	if (anel_k > 0.0) {
		vec3 hv = normalize(LIGHT + VIEW);
		float an = texture(tex_anel, UV + vec2(0.0, dot(NORMAL, hv) * anel_desloc)).r;
		DIFFUSE_LIGHT += an * anel_cor.rgb * anel_k * LIGHT_COLOR * ATTENUATION * smoothstep(0.0, 0.3, ndl);
	}
}
