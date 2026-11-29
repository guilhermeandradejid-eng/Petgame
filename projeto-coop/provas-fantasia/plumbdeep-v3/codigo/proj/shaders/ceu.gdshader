// Fundo da caverna (Sky): degradê da névoa no horizonte até o escuro do teto. Sem isso, o que fica além das
// paredes vira um buraco preto recortado; com isso, a última camada de névoa encontra o fundo sem costura.
shader_type sky;
uniform vec3 horiz = vec3(0.07, 0.093, 0.132);
uniform vec3 topo = vec3(0.012, 0.016, 0.026);
uniform vec3 baixo = vec3(0.06, 0.08, 0.11);
void sky() {
	float y = EYEDIR.y;
	vec3 c = mix(horiz, topo, smoothstep(0.12, 0.6, y));
	c = mix(c, baixo, smoothstep(0.0, -0.3, y));
	COLOR = c;
}
