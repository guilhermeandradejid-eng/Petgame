// Contorno da casca invertida (malha 'contorno' do GLB: cópia com normais suaves, faces viradas). Espessura
// mínima em tela (px por 1080 linhas) somada à espessura assada; cor escura própria do personagem.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform float px = 1.6;
uniform float px_ref = 1080.0;
uniform vec3 cor : source_color = vec3(0.06, 0.04, 0.08);
uniform float flash_k = 0.0;
void vertex() {
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 nv = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	bool ortho = PROJECTION_MATRIX[3][3] > 0.5;
	float span = abs(ortho ? 2.0 / PROJECTION_MATRIX[1][1] : (-vp.z) * 2.0 / PROJECTION_MATRIX[1][1]);
	vp.xyz += nv * (px / px_ref * span);
	POSITION = PROJECTION_MATRIX * vp;
	if (IN_SHADOW_PASS) { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }
}
void fragment() {
	ALBEDO = mix(cor, vec3(1.0, 0.9, 0.9), flash_k * 0.6);
}
