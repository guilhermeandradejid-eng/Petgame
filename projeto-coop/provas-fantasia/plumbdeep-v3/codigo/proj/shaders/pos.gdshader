// Rodada 2 (cenário): PÓS-PROCESSAMENTO de tela, igual no PC e no iPhone (camada 2D por cima do 3D, lê a tela já
// pronta em espaço de exibição). Gradação de cor por LUT 3D gerada por código (pos.gd: sombras frias puxadas para
// azul-petróleo, luzes quentes para âmbar, curva em S suave), vinheta fria, aberração cromática mínima só nos
// golpes pesados (o juice liga 'ab') e um grão finíssimo que mexe por quadro. Custo: uma cópia de tela e 1 a 3
// leituras por pixel.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D tela : hint_screen_texture, filter_linear;
uniform sampler3D lut : filter_linear;
uniform float lut_k = 1.0;
uniform float vinheta = 0.5;
uniform vec3 vinheta_cor = vec3(0.45, 0.52, 0.66);
uniform float ab = 0.0;
uniform float grao = 0.012;
uniform float quadro = 0.0;
float hh(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c;
	if (ab > 0.0) {
		vec2 d = (uv - 0.5) * ab;
		c = vec3(texture(tela, uv + d).r, texture(tela, uv).g, texture(tela, uv - d).b);
	} else {
		c = texture(tela, uv).rgb;
	}
	vec3 q = clamp(c, 0.0, 1.0) * (32.0 / 33.0) + 0.5 / 33.0;
	vec3 g = texture(lut, q).rgb;
	c = mix(c, g, lut_k);
	vec2 p = (uv - 0.5) * vec2(1.65, 1.8);
	float v = smoothstep(0.45, 1.3, length(p)) * vinheta;
	c *= mix(vec3(1.0), vinheta_cor * 0.55, v);
	c += (hh(FRAGCOORD.xy + quadro * 17.0) - 0.5) * grao;
	COLOR = vec4(c, 1.0);
}
