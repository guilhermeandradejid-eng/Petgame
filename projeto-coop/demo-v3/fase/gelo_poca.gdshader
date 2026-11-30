// Poça congelada (reação Gelo + Água): placa de gelo azul-gelo e branca sobre a água, com rachaduras em células,
// bolhas presas, brilho frio na borda e um degelo que avança da borda para o meio (k: 1 congelada .. 0 água).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, world_vertex_coords;
uniform vec3 centro = vec3(0.0);
uniform vec2 raio = vec2(6.8, 4.6);
uniform float k = 0.0;
uniform float tempo = 0.0;
uniform sampler2D prof_tex : filter_linear, repeat_disable;   // v4: a mesma profundidade da água (fase.gd)
uniform vec4 prof_ret = vec4(0.0, 0.0, 1.0, 1.0);
uniform float tem_prof = 0.0;
varying vec3 wp;
void vertex() { wp = VERTEX; }
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 cel(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float d1 = 8.0, d2 = 8.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = vec2(h21(i + g), h21(i + g + 17.3)) * 0.8 + 0.1;
		float d = length(g + o - f);
		if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
	}
	return vec2(d1, d2 - d1);
}
void fragment() {
	vec2 q = (wp.xz - centro.xz) / raio;
	float rr = length(q);
	// o gelo cresce da borda para o meio (k) e some do meio para a borda no degelo
	float frente = 1.0 - k * 1.05;
	float beira = smoothstep(0.92, 0.86, rr);
	// v4: com a profundidade real, o gelo vai até a margem de verdade (a mesma da água)
	if (tem_prof > 0.5) beira = smoothstep(0.0, 0.03, (texture(prof_tex, (wp.xz - prof_ret.xy) / prof_ret.zw).r - 0.25) / 0.75);
	float dentro = beira * smoothstep(frente - 0.04, frente + 0.04, 0.92 - min(rr, 0.92));
	if (dentro < 0.01) discard;
	vec2 c1 = cel(wp.xz * 0.9);
	vec2 c2 = cel(wp.xz * 2.7 + 3.0);
	float racha = smoothstep(0.05, 0.0, c1.y) * 0.9 + smoothstep(0.035, 0.0, c2.y) * 0.45;
	vec3 gelo = mix(vec3(0.32, 0.55, 0.72), vec3(0.62, 0.82, 0.95), c1.x * 0.6 + 0.2);
	gelo = mix(gelo, vec3(0.92, 0.97, 1.0), racha);
	// bolhas presas
	float b = step(0.95, h21(floor(wp.xz * 6.0))) * smoothstep(0.22, 0.05, length(fract(wp.xz * 6.0) - 0.5));
	gelo = mix(gelo, vec3(0.85, 0.95, 1.0), b * 0.6);
	// borda acesa e cintilação
	float borda = smoothstep(0.78, 0.92, rr) + smoothstep(frente + 0.08, frente, 0.92 - rr) * step(0.02, k) * (1.0 - step(0.99, k));
	float cint = step(0.985, h21(floor(wp.xz * 9.0) + floor(tempo * 6.0))) * smoothstep(0.28, 0.0, length(fract(wp.xz * 9.0) - 0.5));
	gelo += vec3(0.5, 0.8, 1.0) * borda * 0.5 + vec3(1.0) * cint * 0.7;
	ALBEDO = gelo * 0.55;
	ALPHA = dentro * (0.78 + 0.2 * racha);
}
