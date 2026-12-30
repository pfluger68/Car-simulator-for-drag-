shader_type spatial;
// Pintura de auto: base, escamas metálicas y barniz. Encima, lo que le pasó a
// esa chapa: sol, óxido, bollos, tierra, o el trabajo de taller a medio hacer.
uniform vec3 col : source_color = vec3(0.5);
uniform vec3 stripe_col : source_color = vec3(0.9);
uniform int design = 0; // CarBuild.DESIGNS
uniform vec4 size = vec4(4.2, 1.3, 0.9, 0.0); // largo, alto, cintura y centro entre ejes
uniform int num = -1; // número en puertas y capot
uniform sampler2D digits : filter_linear_mipmap_anisotropic; // tira del 0 al 9
uniform float metallic_paint = 0.5;
uniform float rust = 0.0;
uniform float dent = 0.0;
uniform float fade = 0.0;
uniform float dirt = 0.0;
uniform int stage = 0; // 1 chapa pelada, 2 masilla, 3 fondo
uniform float seed = 0.0;
uniform float glow = 0.0; // resaltado al elegir
uniform sampler2D mask : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 p;
varying vec3 n0;

vec3 tri(sampler2D t, vec3 q, vec3 w) { return texture(t, q.zy).rgb * w.x + texture(t, q.xz).rgb * w.y + texture(t, q.xy).rgb * w.z; }
float bumps(vec3 q) { q = q * 5.5 + seed * 3.1; return sin(q.x * 1.3 + sin(q.y * 1.7)) * sin(q.y * 1.1 + q.z) * sin(q.z * 1.4 + sin(q.x)); }
float hash(vec3 q) { q = fract(q * 0.1031); q += dot(q, q.zyx + 31.32); return fract((q.x + q.y) * q.z); }

float edge(float v) { float f = max(fwidth(v), 0.0005) * 0.7; return smoothstep(-f, f, v); }

// Dónde va el segundo color: 0 a 1.
float vinyl() {
	float a = abs(p.x); float up = smoothstep(0.45, 0.62, normalize(n0).y);
	float fb = max(up, step(0.75, abs(normalize(n0).z))); // techo, capot, trompa y cola
	float z = p.z / size.x; // -0.5 cola, 0.5 trompa
	if (design == 1) return edge(a - 0.09) * edge(0.30 - a) * fb;
	if (design == 2) return edge(0.24 - a) * fb;
	if (design == 3) return max(edge(p.x - 0.22) * edge(0.44 - p.x), edge(p.x - 0.49) * edge(0.54 - p.x)) * fb;
	float y = p.y;
	if (design == 4) return edge(0.40 + 0.05 * z - y);
	if (design == 5) return max(edge(0.62 + 0.10 * z - y) * edge(y - (0.53 + 0.10 * z)), edge(0.50 + 0.10 * z - y) * edge(y - (0.475 + 0.10 * z)));
	if (design == 6) { // damero que se deshace hacia adelante
		vec2 g = abs(normalize(n0).x) > 0.55 ? vec2(p.z, p.y) : abs(normalize(n0).y) > 0.6 ? p.xz : p.xy;
		vec2 id = floor(g / 0.11);
		return mod(id.x + id.y, 2.0) * edge(-0.12 - z + 0.10 * fract(sin(dot(id, vec2(12.98, 78.2))) * 4375.5));
	}
	if (design == 7) return edge(0.20 - abs(y - 0.55) * 0.9 - abs(z - 0.02) * 0.36) * (1.0 - up) * edge(abs(y - 0.55) - 0.035) + (up * edge(0.32 - a - (0.5 - z) * 0.3));
	if (design == 8) return edge(y - size.z + 0.03);
	return 0.0;
}

vec3 racing_number(vec3 c) {
	vec3 n = normalize(n0);
	vec2 q; float r = 0.215;
	if (abs(n.x) > 0.6) q = vec2((p.z - size.w - 0.12) * -sign(n.x), p.y - (size.z - 0.27));
	else return c;
	float d = length(q);
	c = mix(c, vec3(0.90, 0.89, 0.85), edge(r - d));
	c = mix(c, vec3(0.015), edge(r - d) * edge(d - r + 0.012));
	bool two = num > 9;
	vec2 u = vec2(q.x / (two ? 0.125 : 0.155), 0.5 - q.y / 0.26);
	if (u.y < 0.0 || u.y > 1.0) return c;
	int dig = num; float ux = u.x + 0.5;
	if (two) { ux = u.x + 1.0; dig = ux < 1.0 ? num / 10 : num % 10; if (ux >= 1.0) ux -= 1.0; }
	if (ux < 0.0 || ux > 1.0 || abs(u.x) > 1.0) return c;
	float k = texture(digits, vec2((float(dig) + clamp(ux, 0.02, 0.98)) / 10.0, u.y)).r;
	return mix(c, vec3(0.012), smoothstep(0.4, 0.6, k));
}

void vertex() {
	p = VERTEX;
	n0 = NORMAL;
	VERTEX -= NORMAL * (dent * 0.022 * max(0.0, bumps(VERTEX)));
}

void fragment() {
	vec3 w = pow(abs(normalize(n0)), vec3(4.0)); w /= w.x + w.y + w.z;
	vec3 q = p + seed * 0.37;
	vec3 m1 = tri(mask, q * 0.55, w);
	float low = 1.0 - smoothstep(0.25, 0.85, p.y);
	vec3 n = normalize(NORMAL);
	// Bollos: la normal se tuerce y se nota en el reflejo
	if (dent > 0.01) {
		float e = 0.02;
		float b0 = max(0.0, bumps(p));
		vec3 g = vec3(max(0.0, bumps(p + vec3(e, 0, 0))) - b0, max(0.0, bumps(p + vec3(0, e, 0))) - b0, max(0.0, bumps(p + vec3(0, 0, e))) - b0) / e;
		g -= normalize(n0) * dot(g, normalize(n0));
		n = normalize(n + (VIEW_MATRIX * MODEL_MATRIX * vec4(g * dent * 0.055, 0.0)).xyz);
	}
	vec3 c = col;
	c = mix(c, stripe_col, vinyl());
	if (num >= 0) c = racing_number(c);
	// Escamas
	float near = 1.0 - smoothstep(1.5, 5.0, -VERTEX.z);
	float fl = hash(floor(p * 900.0));
	float spark = near * metallic_paint * (1.0 - fade) * step(0.93, fl) * fl;
	float facing = clamp(dot(n, VIEW), 0.0, 1.0);
	c *= mix(1.0, 0.72 + 0.42 * facing, metallic_paint);
	c += spark * (c * 1.6 + 0.03);
	float rough = mix(0.42, 0.30, metallic_paint);
	float coat = 1.0;
	float coat_r = 0.025;
	float metal = metallic_paint * 0.35;
	// Sol y años
	float f = clamp(fade * 1.15 - (1.0 - m1.g) * 0.35, 0.0, 1.0);
	c = mix(c, mix(vec3(dot(c, vec3(0.33))), c, 0.62) * 0.92 + 0.045, f);
	rough = mix(rough, 0.72, f); metal *= 1.0 - f;
	coat *= 1.0 - smoothstep(0.15, 0.7, f); coat_r = mix(coat_r, 0.35, f);
	float scr = m1.b * clamp(fade * 1.3 + dent, 0.0, 1.0);
	c = mix(c, c * 1.25 + 0.08, scr * 0.6); coat *= 1.0 - scr * 0.7;
	// Trabajo de taller
	if (stage == 1) {
		float br = texture(mask, vec2(p.z * 0.4 + p.x, p.y * 14.0)).r;
		c = mix(vec3(0.50, 0.51, 0.52), vec3(0.64, 0.65, 0.66), br); metal = 0.9; rough = 0.34 + 0.16 * br; coat = 0.0;
	} else if (stage == 2) {
		float k = smoothstep(0.45, 0.55, m1.g);
		c = mix(vec3(0.55, 0.56, 0.57), vec3(0.78, 0.66, 0.44), k); metal = mix(0.9, 0.0, k); rough = mix(0.4, 0.85, k); coat = 0.0;
	} else if (stage == 3) { c = vec3(0.36, 0.37, 0.38) * (0.97 + 0.06 * m1.g); metal = 0.0; rough = 0.62; coat = 0.0; }
	// Óxido: la máscara es pareja, así que el umbral es la superficie comida
	if (rust > 0.005) {
		vec3 m2 = tri(mask, q * 1.9 + 0.31, w);
		float r = m1.r * 0.72 + m2.r * 0.28;
		float t = 1.0 - rust * (0.42 + 0.62 * low) - 0.02;
		float ox = smoothstep(t, t + 0.025, r);
		float bub = smoothstep(t - 0.07, t, r) * (1.0 - ox);
		vec3 rc = tri(rust_c, q * 2.2, w);
		vec3 rn = tri(rust_n, q * 2.2, w) * 2.0 - 1.0;
		c = mix(c, c * 0.55 + vec3(0.12, 0.05, 0.02), bub);
		c = mix(c, rc * (0.75 + 0.5 * m2.g), ox);
		n = normalize(n + (rn.x * vec3(1.0, 0.0, 0.0) + rn.y * vec3(0.0, 1.0, 0.0)) * (ox * 0.75 + bub * 0.5));
		rough = mix(rough, 0.94, ox); metal *= 1.0 - ox; coat *= 1.0 - max(ox, bub * 0.6);
		// Chorreaduras
		float drip = smoothstep(t - 0.16, t, tri(mask, vec3(q.x * 0.55, q.y * 0.12, q.z * 0.55), w).r) * (1.0 - ox) * abs(n0.x);
		c = mix(c, c * vec3(0.75, 0.55, 0.42), drip * rust * 0.7);
	}
	// Tierra: abajo y sobre lo horizontal
	float d = clamp(dirt * (0.25 + 1.3 * low + 0.35 * max(0.0, n0.y)) * (0.55 + 0.75 * m1.g), 0.0, 0.92);
	c = mix(c, vec3(0.30, 0.245, 0.18), d * 0.8);
	rough = mix(rough, 0.95, d); coat *= 1.0 - d; metal *= 1.0 - d;
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = coat_r;
	NORMAL = n;
	EMISSION = vec3(1.0, 0.72, 0.15) * glow * (0.12 + 0.5 * pow(1.0 - facing, 2.0));
}
