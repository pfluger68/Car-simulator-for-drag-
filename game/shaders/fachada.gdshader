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
	float foot = min(sz.x, sz.z) < 0.31 ? 0.3 : 0.8; // parte enterrada
	float h = lp.y + sz.y * 0.5 - foot;
	float H = sz.y - foot;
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
		col = mix(col, vec3(0.32, 0.18, 0.11), smoothstep(0.55, 0.9, hash(vec2(floor(u * 1.1), tint))) * (1.0 - h / H) * 0.8);
		rough = 0.62; metal = 0.35;
		nn.x = cos(u * 22.0) * 0.55 * clamp(1.5 - fwidth(u) * 14.0, 0.0, 1.0);
		float ox = smoothstep(0.62, 0.8, grime.r + 0.35 * smoothstep(1.2, 0.0, h) + 0.2 * (tint - 0.5));
		col = mix(col, sqrt(texture(oxi_c, tuv * 0.6).rgb), ox); rough = mix(rough, 0.95, ox); metal *= 1.0 - ox;
		if (H > 2.9 && side && !xf && ln.z > 0.5 && abs(u) < min(2.6, wide * 0.36) && h < min(3.4, H * 0.75)) { col = vec3(0.035); rough = 1.0; metal = 0.0; }
	} else if (side) {
		bool brick = fract(tint * 5.99) > 0.62 && style != 2.0;
		if (brick) { col = sqrt(texture(lad_c, tuv * 0.5).rgb) * 0.95; nn = (texture(lad_n, tuv * 0.5).rg * 2.0 - 1.0) * 0.9; }
		else { col *= sqrt(texture(rev_c, tuv * 0.4).rgb) * 1.1; nn = (texture(rev_n, tuv * 0.4).rg * 2.0 - 1.0) * 0.9; }
		col *= 0.86 + 0.2 * grime.g;
		col = mix(col, col * vec3(0.62, 0.56, 0.48), smoothstep(0.9, 0.0, h) * grime.r * 0.8);
		float n = max(1.0, floor((wide - 0.8) / 2.9));
		float cell = (u / wide + 0.5) * n;
		float cw = wide / n;
		float fl = floor(h / 3.2);
		vec2 w = vec2((fract(cell) - 0.5) * cw, h - fl * 3.2);
		bool top = fl * 3.2 + 2.6 < H;
		bool front = !xf && ln.z > 0.5;
		bool shop = style >= 4.0 && front && h < 3.05;
		bool balcony = style == 5.0 && front && fl > 0.5;
		float half_w = style == 3.0 ? 0.5 : balcony ? 0.85 : 0.66 + 0.16 * step(0.5, fract(tint * 7.3));
		float lo = balcony ? 0.12 : 0.95; float hi = 2.35;
		bool door = front && !shop && style != 2.0 && fl < 0.5 && floor(cell) == floor(n * 0.5);
		bool win = abs(w.x) < half_w && w.y > lo && w.y < hi && top && !door;
		bool frame = abs(w.x) < half_w + 0.10 && w.y > lo - 0.12 && w.y < hi + 0.1 && top && !door;
		float k = hash(vec2(floor(cell), fl) + tint * 40.0);
		float blur = clamp(1.4 - fwidth(u) * 8.0, 0.0, 1.0);
		if (style == 2.0 && front) { win = h > 0.35 && h < H - 1.3 && abs(fract(u / 3.0) - 0.5) < 0.47; frame = false; }
		if (style == 3.0) { frame = false; if (win) { win = false; col = vec3(0.03); } }
		if (shop) { // vidriera con puerta de vidrio
			float bay = cell; float bx = (fract(bay) - 0.5) * cw;
			bool sd = floor(bay) == floor(n * 0.5);
			bool glassy = abs(bx) < cw * 0.5 - 0.12 && h < 2.72 && h > (sd ? 0.05 : 0.42);
			vec3 trim[3] = vec3[](vec3(0.20, 0.21, 0.22), vec3(0.62, 0.60, 0.56), vec3(0.36, 0.20, 0.13));
			nn = vec2(0.0); frame = false; win = false;
			col = h < 0.42 && !sd ? col * 0.55 : trim[int(fract(tint * 11.0) * 2.99)]; rough = 0.5;
			if (glassy) {
				float dx = min(cw * 0.5 - 0.12 - abs(bx), 2.72 - h);
				amb = 0.45 + 0.55 * smoothstep(0.0, 0.25, dx);
				vec2 g = vec2(u, h) / vec2(0.42, 0.55);
				float it = hash(floor(g) + tint * 90.0);
				vec2 gf = abs(fract(g) - vec2(0.5, 0.36));
				vec3 wares[5] = vec3[](vec3(0.62,0.28,0.18), vec3(0.70,0.62,0.42), vec3(0.24,0.36,0.46), vec3(0.42,0.50,0.30), vec3(0.75,0.72,0.68));
				col = mix(vec3(0.20, 0.17, 0.13), vec3(0.09, 0.09, 0.09), smoothstep(0.3, 2.6, h));
				if (!sd && h < 2.1 && it > 0.35 && gf.x < 0.16 + 0.2 * fract(it * 7.0) && gf.y < 0.2 + 0.14 * fract(it * 17.0)) col = wares[int(fract(it * 31.0) * 4.99)] * 0.62;
				if (!sd && gf.y > 0.46 && h < 2.1) col = vec3(0.30, 0.27, 0.22);
				if (sd && (abs(bx) < 0.03 || abs(bx) > cw * 0.5 - 0.2 || abs(h - 1.05) < 0.04)) col = vec3(0.45, 0.46, 0.46);
				glow = (col * 1.5 + 0.05) * vec3(1.0, 0.78, 0.48) * night * 0.85;
				rough = 0.09; metal = 0.15;
			}
		}
		if (frame) col = mix(col, vec3(0.85, 0.82, 0.75), 0.6);
		if (frame && !win) { nn = vec2(0.0); rough = 0.6; }
		if (frame && w.y < lo) col *= 0.75;
		if (win) {
			nn = vec2(0.0);
			vec2 iw = vec2(half_w - abs(w.x), min(w.y - lo, hi - w.y));
			if (style != 2.0) amb = 0.35 + 0.65 * smoothstep(0.0, 0.14, min(iw.x, iw.y));
			col = mix(vec3(0.05, 0.07, 0.08), vec3(0.30, 0.27, 0.20), step(0.7, k) * 0.7);
			if (k > 0.55 || (style == 2.0 && front)) glow = vec3(1.0, 0.62, 0.28) * night * (0.5 + fract(k * 13.0)) * 0.8;
			rough = 0.12; metal = 0.2;
			if (style != 2.0) {
				float drop = hi - (hi - lo) * (k < 0.35 ? 0.35 + k : k > 0.92 ? 1.0 : 0.0); // persiana
				if (w.y > drop) { col = mix(vec3(0.40, 0.36, 0.29), vec3(0.30, 0.34, 0.30), step(0.5, fract(tint * 5.0))) * (1.0 - 0.3 * blur * step(0.75, fract(h * 11.0))); rough = 0.8; metal = 0.0; glow = vec3(0.0); }
				else if (abs(w.x) < 0.035 || iw.x < 0.05 || iw.y < 0.05) { col = vec3(0.70, 0.69, 0.66); rough = 0.5; metal = 0.0; glow *= 0.2; }
				else if (abs(w.x) > half_w * 0.62 && fract(k * 23.0) > 0.4) { col = vec3(0.50, 0.46, 0.40) * (0.75 + 0.25 * sin(w.x * 60.0) * blur); }
			}
		}
		if (door) {
			float ax = abs(w.x);
			if (ax < 0.62 && h < 2.35) { col = vec3(0.70, 0.67, 0.60); nn = vec2(0.0); }
			if (ax < 0.5 && h < 2.2) {
				vec3 wood[4] = vec3[](vec3(0.30,0.17,0.09), vec3(0.14,0.25,0.22), vec3(0.42,0.14,0.10), vec3(0.20,0.22,0.26));
				col = wood[int(fract(tint * 9.0) * 3.99)];
				vec2 panel = abs(vec2(abs(w.x) - 0.25, mod(h, 1.05) - 0.55)) - vec2(0.15, 0.36);
				col *= 1.0 - 0.3 * smoothstep(0.03, 0.0, abs(max(panel.x, panel.y))) * blur;
				if (abs(w.x - 0.42) < 0.03 && abs(h - 1.02) < 0.05) { col = vec3(0.75, 0.66, 0.40); metal = 0.7; }
				rough = 0.55;
			}
		}
		if (!win && !shop) col *= mix(0.62, 1.0, smoothstep(0.0, 0.5, h));
		if (h > H - 0.22) col *= 0.8;
		if (style == 3.0) col = mix(col, vec3(0.33, 0.30, 0.22), 0.5 * hash(floor(vec2(u, h) * 2.0)));
	} else col = vec3(0.36, 0.34, 0.32);
	EMISSION = glow;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tw * nn.x + vec3(0.0, nn.y, 0.0), 0.0)).xyz * (1.0 - smoothstep(40.0, 120.0, length(VERTEX))));
	AO = amb;
	ALBEDO = col * col; ROUGHNESS = rough; METALLIC = metal; SPECULAR = 0.35;
}
