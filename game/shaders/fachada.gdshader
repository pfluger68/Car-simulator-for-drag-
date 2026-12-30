shader_type spatial;
varying vec3 lp; varying flat vec3 sz; varying vec3 ln; varying flat float style; varying flat float tint;
uniform float night = 0.0;
uniform sampler2D rev_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rev_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lad_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lad_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D oxi_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mask : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 tw;
void vertex() {
	sz = INSTANCE_CUSTOM.xyz; style = floor(INSTANCE_CUSTOM.w); tint = fract(INSTANCE_CUSTOM.w);
	lp = VERTEX * sz; ln = NORMAL;
	tw = normalize((MODEL_MATRIX * vec4(abs(ln.x) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0), 0.0)).xyz);
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.98, 78.23))) * 43758.5); }
void fragment() {
	float h = lp.y + sz.y * 0.5;
	bool side = abs(ln.y) < 0.5;
	bool xf = abs(ln.x) > 0.5;
	float u = xf ? lp.z : lp.x;
	float wide = xf ? sz.z : sz.x;
	vec3 pal[6] = vec3[](vec3(0.72,0.66,0.54), vec3(0.62,0.42,0.32), vec3(0.75,0.73,0.68), vec3(0.50,0.56,0.55), vec3(0.72,0.58,0.36), vec3(0.58,0.50,0.45));
	vec3 col = pal[int(tint * 5.99)];
	vec2 tuv = vec2(u, -h); vec2 nn = vec2(0.0); float amb = 1.0;
	vec3 grime = texture(mask, tuv * 0.11 + tint * 7.0).rgb;
	float rough = 0.9; float metal = 0.0; vec3 glow = vec3(0.0);
	if (style == 1.0) { // chapa acanalada
		float w = mix(0.5, sin(u * 22.0) * 0.5 + 0.5, clamp(1.5 - fwidth(u) * 14.0, 0.0, 1.0));
		vec3 tin[3] = vec3[](vec3(0.50,0.52,0.52), vec3(0.42,0.22,0.16), vec3(0.32,0.42,0.38));
		col = tin[int(tint * 2.99)] * (0.75 + 0.25 * w);
		col = mix(col, vec3(0.32, 0.18, 0.11), smoothstep(0.55, 0.9, hash(vec2(floor(u * 1.1), tint))) * (1.0 - h / sz.y) * 0.8);
		rough = 0.62; metal = 0.35;
		nn.x = cos(u * 22.0) * 0.55 * clamp(1.5 - fwidth(u) * 14.0, 0.0, 1.0);
		float ox = smoothstep(0.62, 0.8, grime.r + 0.35 * smoothstep(1.2, 0.0, h) + 0.2 * (tint - 0.5));
		col = mix(col, sqrt(texture(oxi_c, tuv * 0.6).rgb), ox); rough = mix(rough, 0.95, ox); metal *= 1.0 - ox;
		if (sz.y > 2.9 && side && !xf && ln.z > 0.5 && abs(u) < min(2.6, wide * 0.36) && h < min(3.4, sz.y * 0.75)) { col = vec3(0.035); rough = 1.0; metal = 0.0; }
	} else if (side) {
		bool brick = fract(tint * 5.99) > 0.62 && style != 2.0;
		if (brick) { col = sqrt(texture(lad_c, tuv * 0.5).rgb) * 0.95; nn = (texture(lad_n, tuv * 0.5).rg * 2.0 - 1.0) * 0.9; }
		else { col *= sqrt(texture(rev_c, tuv * 0.4).rgb) * 1.1; nn = (texture(rev_n, tuv * 0.4).rg * 2.0 - 1.0) * 0.9; }
		col *= 0.86 + 0.2 * grime.g;
		col = mix(col, col * vec3(0.62, 0.56, 0.48), smoothstep(0.9, 0.0, h) * grime.r * 0.8);
		float n = max(1.0, floor((wide - 0.8) / 2.9));
		float cell = (u / wide + 0.5) * n;
		float cw = wide / n;
		vec2 w = vec2((fract(cell) - 0.5) * cw, mod(h, 3.2));
		bool top = floor(h / 3.2) * 3.2 + 2.6 < sz.y;
		bool front = !xf && ln.z > 0.5;
		bool win = abs(w.x) < 0.62 && w.y > 1.0 && w.y < 2.25 && top;
		bool frame = abs(w.x) < 0.72 && w.y > 0.92 && w.y < 2.35 && top;
		if (style == 2.0 && front) { win = h > 0.35 && h < sz.y - 1.3 && abs(fract(u / 3.0) - 0.5) < 0.47; frame = false; }
		if (style == 3.0) { frame = false; if (win) { win = false; col = vec3(0.03); } }
		if (frame) col = mix(col, vec3(0.85, 0.82, 0.75), 0.6);
		if (frame && !win) { nn = vec2(0.0); rough = 0.6; }
		if (win) {
			nn = vec2(0.0); vec2 iw = abs(w - vec2(0.0, 1.62)); if (style != 2.0 && style != 3.0) amb = 0.35 + 0.65 * smoothstep(0.0, 0.14, min(0.62 - iw.x, 0.63 - iw.y));
			float k = hash(vec2(floor(cell), floor(h / 3.2)) + tint * 40.0);
			col = mix(vec3(0.05, 0.07, 0.08), vec3(0.30, 0.27, 0.20), step(0.7, k) * 0.7); if (k > 0.55 || (style == 2.0 && front)) glow = vec3(1.0, 0.62, 0.28) * night * (0.5 + fract(k * 13.0)) * 0.8; rough = 0.12; metal = 0.2;
			if (style != 2.0 && k < 0.35 && w.y > 1.5) { col = vec3(0.34, 0.30, 0.24); rough = 0.8; metal = 0.0; }
		}
		if (front && style != 2.0 && abs(u) < 0.5 && h < 2.15) { col = mix(vec3(0.24, 0.14, 0.08), vec3(0.12, 0.22, 0.2), step(0.5, tint)); }
		if (!win) col *= mix(0.55, 1.0, smoothstep(0.0, 0.7, h));
		if (h > sz.y - 0.22) col *= 0.8;
		if (style == 3.0) col = mix(col, vec3(0.33, 0.30, 0.22), 0.5 * hash(floor(vec2(u, h) * 2.0)));
	} else col = vec3(0.36, 0.34, 0.32);
	EMISSION = glow;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tw * nn.x + vec3(0.0, nn.y, 0.0), 0.0)).xyz * (1.0 - smoothstep(40.0, 120.0, length(VERTEX))));
	AO = amb;
	ALBEDO = col * col; ROUGHNESS = rough; METALLIC = metal; SPECULAR = 0.35;
}
