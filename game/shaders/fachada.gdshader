shader_type spatial;
varying vec3 lp; varying flat vec3 sz; varying vec3 ln; varying flat float style; varying flat float tint;
uniform float night = 0.0;
uniform sampler2D rev_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rev_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lad_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lad_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D oxi_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mask : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 tw; varying vec3 wn;
void vertex() {
	sz = INSTANCE_CUSTOM.xyz; style = floor(INSTANCE_CUSTOM.w); tint = fract(INSTANCE_CUSTOM.w);
	lp = VERTEX * sz; ln = NORMAL;
	tw = normalize((MODEL_MATRIX * vec4(abs(ln.x) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0), 0.0)).xyz);
	wn = normalize((MODEL_MATRIX * vec4(ln, 0.0)).xyz);
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.98, 78.23))) * 43758.5); }
// Interior de un local visto por la vidriera: se sigue la mirada hasta la pared, el piso o el techo.
// q: punto en el vidrio (x desde el centro, y desde el piso); sl: cuánto se corre por metro hacia adentro.
vec3 room(vec2 q, vec2 sl, float X, float id, float far) {
	float D = 3.6; float Y = 2.95;
	float tx = abs(sl.x) < 0.0001 ? 99.0 : ((sl.x > 0.0 ? X : -X) - q.x) / sl.x;
	float ty = abs(sl.y) < 0.0001 ? 99.0 : ((sl.y > 0.0 ? Y : 0.0) - q.y) / sl.y;
	float t = min(min(tx, ty), D);
	vec3 h = vec3(q + sl * t, t);
	vec3 wares[6] = vec3[](vec3(0.50,0.12,0.07), vec3(0.55,0.42,0.18), vec3(0.08,0.17,0.32), vec3(0.20,0.30,0.11), vec3(0.62,0.58,0.50), vec3(0.30,0.13,0.20));
	vec3 walls[3] = vec3[](vec3(0.52,0.47,0.38), vec3(0.36,0.44,0.43), vec3(0.50,0.38,0.28));
	vec3 wall = walls[int(id * 2.99)];
	vec3 c;
	if (t == ty && sl.y > 0.0) c = mix(vec3(0.42), vec3(2.6, 2.4, 2.0), step(abs(h.x), 0.16) * step(0.35, fract(h.z * 0.62)));
	else if (t == ty) c = mix(vec3(0.30, 0.27, 0.23), vec3(0.17, 0.15, 0.13), mod(floor(h.x * 2.5) + floor(h.z * 2.5), 2.0) * (1.0 - far) + 0.5 * far);
	else { // estantes con mercadería
		vec2 g = vec2(t == tx ? h.z + 9.0 : h.x, h.y);
		c = wall;
		if (h.y < 2.15) {
			float row = floor(g.y / 0.43); float ry = fract(g.y / 0.43) * 0.43;
			float k = hash(vec2(floor(g.x / 0.21), row) + id * 90.0);
			float ix = abs(fract(g.x / 0.21) - 0.5) * 0.21;
			vec3 w = wares[int(fract(k * 31.0) * 5.99)];
			vec3 item = ry < 0.04 ? vec3(0.34, 0.26, 0.17) : k > 0.16 && ix < 0.055 + 0.045 * fract(k * 7.0) && ry < 0.17 + 0.17 * fract(k * 17.0) ? w * (abs(ry - 0.15) < 0.03 ? 1.9 : 1.0) : wall * 0.22;
			c = mix(item, vec3(0.24, 0.19, 0.15), far);
		}
	}
	c *= (0.45 + 0.55 * smoothstep(0.0, 2.6, h.y)) * (1.0 - 0.16 * t / D * 2.0);
	// Mostrador a mitad del local
	vec2 m = q + sl * 1.9;
	if (t > 1.9 && m.y < 1.02 && m.x > -X * 0.25) c = m.y > 0.95 ? vec3(0.45, 0.40, 0.33) : vec3(0.22, 0.13, 0.075) * (0.8 + 0.3 * step(0.06, fract(m.x / 0.6)));
	return c;
}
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
	vec3 vw = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec2 sl = -vec2(dot(vw, tw), vw.y) / max(dot(vw, wn), 0.06);
	float spec = 0.35; bool pane = false;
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
		if (brick) { vec3 lc = texture(lad_c, tuv * 0.5).rgb; lc = mix(textureLod(lad_c, tuv, 12.0).rgb, lc, 0.72); col = sqrt(mix(vec3(dot(lc, vec3(0.3, 0.59, 0.11))), lc, 0.74)) * 0.97; nn = (texture(lad_n, tuv * 0.5).rg * 2.0 - 1.0) * 0.9; }
		else { col *= sqrt(texture(rev_c, tuv * 0.4).rgb) * 1.1; nn = (texture(rev_n, tuv * 0.4).rg * 2.0 - 1.0) * 0.9; }
		col *= 0.86 + 0.2 * grime.g;
		col = mix(col, col * vec3(0.62, 0.56, 0.48), smoothstep(0.9, 0.0, h) * grime.r * 0.8);
		float n = max(1.0, floor((wide - 0.8) / 2.9));
		float cell = (u / wide + 0.5) * n;
		float cw = wide / n;
		float fl = floor(h / 3.2);
		vec2 w = vec2((fract(cell) - 0.5) * cw, h - fl * 3.2);
		float crisp = clamp(1.5 - fwidth(u) * 12.0, 0.0, 1.0);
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
				if (abs(sl.x) + abs(sl.y) > 0.0) {
					vec3 c = room(vec2(bx, h), sl, cw * 0.5, hash(vec2(floor(bay), tint * 50.0)), 1.0 - crisp);
					// Lo que se exhibe contra el vidrio
					vec2 s2 = vec2(bx, h) + sl * 0.35;
					float k2 = hash(vec2(floor(s2.x / 0.34), 3.0) + tint * 70.0);
					if (!sd && abs(s2.x) < cw * 0.5 && (s2.y < 0.62 || (k2 > 0.3 && abs(fract(s2.x / 0.34) - 0.5) < 0.30 && s2.y < 0.74 + 0.34 * fract(k2 * 9.0)))) c = s2.y < 0.62 ? vec3(0.33, 0.28, 0.22) : mix(vec3(0.55, 0.16, 0.08), vec3(0.14, 0.26, 0.36), fract(k2 * 5.0)) * (0.7 + 0.6 * fract(k2 * 23.0));
					glow = c * mix(0.30, 0.95, night) * mix(vec3(1.0), vec3(1.0, 0.80, 0.55), night);
				}
				col = vec3(0.10); rough = 0.04; spec = 0.6; pane = true;
				if (!sd && h > 2.42) { glow *= 0.25; col = trim[int(fract(tint * 11.0) * 2.99)] * 0.8; rough = 0.5; } // banda sobre el vidrio
				if (sd && (abs(bx) < 0.03 || abs(bx) > cw * 0.5 - 0.2 || abs(h - 1.05) < 0.04 || h > 2.3 && h < 2.36)) { col = vec3(0.55, 0.56, 0.56); glow = vec3(0.0); rough = 0.3; metal = 0.6; }
			}
		}
		if (frame) col = mix(col, vec3(0.85, 0.82, 0.75), 0.6);
		if (frame && !win) { nn = vec2(0.0); rough = 0.6; }
		if (frame && w.y < lo) col *= 0.75;
		if (win) {
			nn = vec2(0.0);
			vec2 w0 = w; if (style != 2.0) w += sl * 0.13; // el marco está hundido en la pared
			bool jamb = style != 2.0 && (abs(w.x) > half_w || w.y < lo || w.y > hi);
			vec2 iw = vec2(half_w - abs(w.x), min(w.y - lo, hi - w.y));
			if (style != 2.0) amb = 0.55 + 0.45 * smoothstep(0.0, 0.10, min(iw.x, iw.y));
			col = mix(vec3(0.05, 0.07, 0.08), vec3(0.30, 0.27, 0.20), step(0.7, k) * 0.7);
			if (k > 0.55 || (style == 2.0 && front)) glow = vec3(1.0, 0.62, 0.28) * night * (0.5 + fract(k * 13.0)) * 0.8;
			rough = 0.05; spec = 0.6;
			if (jamb) { col = mix(pal[int(tint * 5.99)], vec3(0.80, 0.77, 0.70), 0.35) * (w.y < lo ? 0.95 : w.y > hi ? 0.42 : 0.62); rough = 0.85; spec = 0.3; glow = vec3(0.0); amb = 0.7; }
			else if (style == 2.0) { glow = room(vec2((fract(u / 3.0) - 0.5) * 3.0, h), sl * 0.6, 1.5, tint, 1.0 - crisp) * mix(0.22, 0.8, night); col = vec3(0.10); pane = true; }
			else {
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
		if (!win && !shop && !pane) {
			float pf = fwidth(u) + 0.004;
			float px = u - wide * 0.5 + 0.28; // bajada de agua
			if (!front && style < 1.0 || style >= 4.0 && !xf) { float on = smoothstep(0.055 + pf, 0.055, abs(px)); col = mix(col, vec3(0.52, 0.52, 0.49) * (0.72 + 0.5 * smoothstep(-0.05, 0.05, px)), on * 0.9); col *= 1.0 - 0.35 * smoothstep(0.06, 0.0, abs(px + 0.10)) * crisp; }
			if (style >= 4.0 && !brick && fl > 0.5) col *= 1.0 - 0.28 * smoothstep(0.018 + pf, 0.018, abs(w.y - 0.02)); // buña en cada piso
			if (!front && h < 0.55 && style != 3.0) { col = mix(col, vec3(0.50, 0.48, 0.45), 0.75) * (0.9 + 0.15 * grime.b); }
			if (frame == false && top && w.y > lo - 0.9 && w.y < lo - 0.12 && abs(w.x) < half_w + 0.1) col *= 1.0 - 0.22 * grime.r * smoothstep(lo - 0.9, lo - 0.12, w.y); // chorreado bajo el alféizar
		}
		if (h > H - 0.22) col *= 0.8;
		if (style == 3.0) col = mix(col, vec3(0.33, 0.30, 0.22), 0.5 * hash(floor(vec2(u, h) * 2.0)));
	} else { col = vec3(0.50, 0.48, 0.45) * (0.72 + 0.4 * texture(mask, lp.xz * 0.09 + tint).g); col *= 1.0 - 0.25 * smoothstep(0.03, 0.0, abs(fract(lp.x) - 0.5)) * clamp(1.4 - fwidth(lp.x) * 8.0, 0.0, 1.0); }
	EMISSION = glow;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tw * nn.x + vec3(0.0, nn.y, 0.0), 0.0)).xyz * (1.0 - smoothstep(40.0, 120.0, length(VERTEX))));
	AO = amb;
	ALBEDO = col * col; ROUGHNESS = rough; METALLIC = metal; SPECULAR = spec;
}
