// Chibi low poly: cor quase sem luz (o atlas pintado carrega o volume); a luz da cena só modula suavemente.
// 'plano' = parte da cor que não depende da luz (multiplicada por 'amb', o tom da cena). Emissão do atlas
// (olhos, isca, fendas: magenta de perigo) escalada por emis_k (telegrafia/fúria). flash = branco de dano.
shader_type spatial;
render_mode cull_back, specular_disabled;
uniform sampler2D cor : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D emis : source_color, hint_default_black, filter_linear_mipmap;
uniform float emis_k = 1.0;
uniform float plano = 0.62;
uniform vec3 amb : source_color = vec3(1.0);
uniform float luz_k = 1.0;
uniform float flash_k = 0.0;
uniform vec3 cor_flash : source_color = vec3(1.0, 0.95, 0.9);
void fragment() {
	vec3 a = texture(cor, UV).rgb;
	ALBEDO = a * (1.0 - plano);
	EMISSION = a * plano * amb + texture(emis, UV).rgb * emis_k * 1.6 + cor_flash * flash_k;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
void light() {
	// meia-lambert suave e achatada: a luz não desenha sombra dura por cima da pintura
	float w = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * mix(0.55, 1.0, w) * luz_k;
}
