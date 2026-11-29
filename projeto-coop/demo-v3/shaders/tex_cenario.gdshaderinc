// Rodada 2 (cenário): amostragem das texturas de detalhe (tools/texturas_cenario.py) em TRIPLANAR, com duas escalas
// giradas entre si (macro x 0,27 e micro x 1) para esconder a repetição. As faces de lado usam v = -y do mundo
// (estratos deitados); o topo usa xz. O normal de tangente vira normal de mundo por plano (com o sinal da face).
// Planos com peso < 2% não são lidos (o chão quase só lê o topo; a parede, os lados).
// Saída: dados RGBA (R valor, G cavidade, B máscara, A altura) e o normal perturbado.
struct Tri { vec4 d; vec3 n; };

vec3 tri_pesos(vec3 n, float k) {
	vec3 w = pow(abs(n), vec3(k));
	return w / (w.x + w.y + w.z);
}

// um plano: dados e a inclinação do normal (tx, ty) já com o v = linha da imagem
void tri_plano(sampler2D td, sampler2D tn, vec2 uv, float s, float giro, inout vec4 d, inout vec2 t, float w, float micro_k) {
	vec2 a = uv * s;
	vec2 b = rot2(uv, giro) * s * 0.27 + vec2(0.37, 0.71);
	vec4 da = texture(td, a);
	vec4 db = texture(td, b);
	vec2 na = texture(tn, a).xy * 2.0 - 1.0;
	vec2 nb = rot2(texture(tn, b).xy * 2.0 - 1.0, -giro);
	vec4 dd = vec4(mix(db.r, da.r, 0.55) + (da.r - 0.5) * 0.2, min(da.g, mix(1.0, db.g, 0.7)), max(da.b * micro_k, db.b * 0.7), da.a * 0.6 + db.a * 0.4);
	d += dd * w;
	t += (na * micro_k + nb * 0.8) * w;
}

Tri tri_cen(sampler2D td, sampler2D tn, vec3 p, vec3 n, float s, float forca_n, float micro_k) {
	vec3 w = tri_pesos(n, 4.0);
	vec4 d = vec4(0.0);
	vec2 tx = vec2(0.0), ty = vec2(0.0), tz = vec2(0.0);
	float sx = n.x >= 0.0 ? 1.0 : -1.0, sy = n.y >= 0.0 ? 1.0 : -1.0, sz = n.z >= 0.0 ? 1.0 : -1.0;
	if (w.x > 0.02) tri_plano(td, tn, vec2(-p.z * sx, -p.y), s, 1.13, d, tx, w.x, micro_k);
	if (w.y > 0.02) tri_plano(td, tn, vec2(p.x, p.z * sy), s, 2.31, d, ty, w.y, micro_k);
	if (w.z > 0.02) tri_plano(td, tn, vec2(p.x * sz, -p.y), s, 0.71, d, tz, w.z, micro_k);
	float ws = w.x * step(0.02, w.x) + w.y * step(0.02, w.y) + w.z * step(0.02, w.z);
	d /= max(ws, 1e-3);
	// (tx, ty) do mapa: x ao longo de u, y = +dH/dlinha. Normal verdadeiro no plano: (tx, -ty) em (u, v).
	vec3 pert = vec3(0.0);
	pert += vec3(0.0, tx.y, -tx.x * sx);                 // lado X: u = -z*sx, v = -y
	pert += vec3(ty.x, 0.0, -ty.y * sy);                 // topo:   u = x, v = z*sy
	pert += vec3(tz.x * sz, tz.y, 0.0);                  // lado Z: u = x*sz, v = -y
	Tri r;
	r.d = d;
	r.n = normalize(n + pert * forca_n);
	return r;
}
