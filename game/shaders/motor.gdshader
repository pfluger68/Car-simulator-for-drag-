shader_type spatial;
// Piezas de motor. COLOR.r = 1 en lo abierto, 0 en los rincones. COLOR.g = 1 en los cantos expuestos.
uniform vec3 col : source_color = vec3(0.5);
uniform vec3 metal_col : source_color = vec3(0.32, 0.32, 0.33); // lo que asoma donde salta la pintura
uniform float metal = 0.0;
uniform float rough = 0.5;
uniform float grain = 0.0;   // piel de fundición
uniform float lines = 0.0;   // marcas de mecanizado
uniform float hatch = 0.0;   // bruñido cruzado
uniform float rusts = 0.0;
uniform float painted = 0.0;
uniform float old = 0.0;     // 0 nueva, 1 abandonada
uniform float oily = 1.0;    // cuánta grasa junta
uniform float heat = 0.0;    // revenido del caño de escape
uniform float seed = 0.0;
uniform sampler2D cast_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 p;
varying vec3 n0;
vec3 tri(sampler2D t, vec3 q, vec3 w) { return texture(t, q.zy).rgb * w.x + texture(t, q.xz).rgb * w.y + texture(t, q.xy).rgb * w.z; }
void vertex() { p = VERTEX; n0 = NORMAL; }
void fragment() {
	vec3 an = abs(normalize(n0));
	vec3 w = pow(an, vec3(6.0)); w /= w.x + w.y + w.z;
	vec3 q = p + seed * 0.37;
	float ao = COLOR.r;
	float edge = COLOR.g;
	vec3 k = tri(mask, q * 3.1, w);
	vec3 k2 = tri(mask, q * 11.0, w);
	vec3 n = normalize(NORMAL);
	vec3 c = col;
	float m = metal;
	float r = rough + (k2.g - 0.5) * 0.10;
	float g = grain;
	vec3 t1 = normalize(cross(n, abs(n.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 t2 = cross(n, t1);
	// Pintura saltada en los cantos
	if (painted > 0.0) {
		float chip = smoothstep(0.80, 0.90, edge * 0.55 + k2.r * 0.42 + old * 0.34 - 0.10);
		c = mix(c * (1.0 - 0.22 * old), metal_col, chip); m = mix(m, 0.8, chip); r = mix(r + old * 0.15, 0.5, chip);
	} else c *= 1.0 + edge * 0.18 * metal;
	c *= 0.90 + 0.20 * k.g;
	if (lines > 0.0) {
		float a = sin((q.x * 0.35 + q.z + q.y * 0.6) * 5200.0) * 0.5 + 0.5;
		float fade = clamp(1.0 - fwidth(q.z + q.x + q.y) * 1600.0, 0.0, 1.0);
		r += (a - 0.5) * 0.16 * lines * fade; n = normalize(n + t1 * (a - 0.5) * 0.10 * lines * fade);
		c *= 1.0 - k.b * 0.12;
	}
	if (hatch > 0.0) {
		float u = atan(n0.x, n0.z) * 0.045;
		float a = max(sin((p.y + u) * 3600.0), sin((p.y - u) * 3600.0));
		float fade = clamp(1.0 - fwidth(p.y + u) * 1100.0, 0.0, 1.0);
		c *= 1.0 - 0.18 * smoothstep(0.6, 1.0, a) * fade; r += 0.12 * a * fade;
	}
	if (heat > 0.0) {
		float h = clamp(k.r * 0.35 + k.g * 0.65, 0.0, 1.0);
		vec3 tint = mix(vec3(0.62, 0.50, 0.30), mix(vec3(0.36, 0.26, 0.40), vec3(0.24, 0.32, 0.46), smoothstep(0.55, 0.85, h)), smoothstep(0.25, 0.6, h));
		c = mix(c, tint, heat * 0.75);
	}
	// Óxido sobre el hierro desnudo
	float ox = 0.0;
	if (rusts > 0.0 && old > 0.02) {
		float e = k.r * 0.62 + k2.r * 0.28 + edge * 0.10;
		float t = 1.02 - old * rusts * 0.72;
		ox = smoothstep(t, t + 0.17, e);
		c = mix(c, tri(rust_c, q * 6.0, w) * 0.62, ox); m *= 1.0 - ox * 0.92; r = mix(r, 0.92, ox);
		vec3 rn = tri(rust_n, q * 6.0, w) * 2.0 - 1.0; n = normalize(n + (t1 * rn.x + t2 * rn.y) * ox * 0.55);
	}
	// Grasa y tierra: primero en los rincones
	float cav = 1.0 - ao;
	float gr = smoothstep(0.55, 1.05, cav * (0.55 + 0.75 * old) + k.r * 0.42 + k2.r * 0.16 + old * oily * 0.62 - 0.12) * clamp(old * 2.2 + 0.10, 0.0, 1.0) * oily;
	float wet = smoothstep(0.35, 0.75, k.g + cav * 0.25);
	c = mix(c, mix(vec3(0.070, 0.055, 0.042), vec3(0.018, 0.015, 0.012), wet), gr * 0.93);
	m *= 1.0 - gr; r = mix(r, mix(0.82, 0.30, wet), gr);
	g = mix(g, 1.15, gr);
	// Polvo en lo que mira hacia arriba
	float dust = clamp(old - 0.25, 0.0, 1.0) * smoothstep(0.2, 0.9, (INV_VIEW_MATRIX * vec4(n, 0.0)).y) * (0.25 + 0.6 * k2.g) * (1.0 - wet * gr);
	c = mix(c, vec3(0.30, 0.25, 0.19), dust * 0.28); r = mix(r, 0.95, dust * 0.45); m *= 1.0 - dust * 0.35;
	if (g > 0.0) { vec3 cn = tri(cast_n, q * 9.0, w) * 2.0 - 1.0; n = normalize(n + (t1 * cn.x + t2 * cn.y) * g * 0.75); }
	ALBEDO = c; METALLIC = clamp(m, 0.0, 1.0); ROUGHNESS = clamp(r, 0.05, 1.0); NORMAL = n;
	AO = mix(1.0, ao, 0.9); AO_LIGHT_AFFECT = 0.45;
	SPECULAR = 0.5;
}
