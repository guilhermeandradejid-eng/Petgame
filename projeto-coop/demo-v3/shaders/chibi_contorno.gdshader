shader_type spatial;
// Contorno fino de casca invertida (passe seguinte do chibi). A normal suavizada vem na TANGENT (o exportador grava
// a média das normais na tangente), assim a casca não abre nas quinas chapadas e acompanha o skinning.
// COLOR.a = espessura relativa (1 no corpo; no cabelo 1 - V^2, afina até a ponta da mecha e não vira bolinha).
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;

uniform vec4 cor : source_color = vec4(0.09, 0.06, 0.07, 1.0);
uniform float px = 1.6;               // espessura em pixels da tela
uniform float flash_k = 0.0;

void vertex() {
	vec3 n = normalize(TANGENT);
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 vn = normalize((MODELVIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec2 d = (PROJECTION_MATRIX * vec4(vn, 0.0)).xy;
	d = d / max(length(d), 1e-5);
	clip.xy += d * px * COLOR.a * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = mix(cor.rgb, vec3(1.0), flash_k);
}
