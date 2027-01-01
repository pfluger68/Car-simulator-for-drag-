shader_type spatial;
// Copia opaca de camino.gdshader para las calles.
// Caminos: asfalto, calle y tierra con textura, huellas, grietas y líneas gastadas.
// UV.x va de borde a borde, UV.y cada 9 m a lo largo.
uniform int kind = 2; // 0 tierra, 1 calle, 2 ruta
uniform float width = 8.0;
uniform vec4 towns[10]; // centro del pueblo y media extensión
uniform float block = 92.0;
uniform sampler2D asf_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asf_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rip_c : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rip_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mask : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float band(float v, float a, float b, float s) { return smoothstep(a - s, a + s, v) * smoothstep(b + s, b - s, v); }
void fragment() {
	vec2 p = wp.xz;
	float x = (UV.x - 0.5) * width; // metros desde el centro
	float e = width * 0.5 - abs(x);
	// En los pueblos las calles forman una cuadrícula: con la posición alcanza para
	// saber dónde están las esquinas y pintar sendas peatonales y líneas.
	float along = 1000.0; float mark = 0.0; float yel = 0.0;
	if (width > 10.5) for (int i = 0; i < 10; i++) {
		vec2 q = p - towns[i].xy;
		if (abs(q.x) > towns[i].z + 6.0 || abs(q.y) > towns[i].w + 6.0) continue;
		vec2 g = mod(q + towns[i].zw + block * 0.5, block) - block * 0.5;
		vec2 a = abs(g);
		bool ns = a.x < a.y; // calle que corre en z
		x = ns ? g.x : g.y;
		along = ns ? a.y : a.x;
		float across = ns ? q.x : q.y;
		vec2 lim = ns ? vec2(q.y, towns[i].w) : vec2(q.x, towns[i].z);
		float s = max(fwidth(p.x), fwidth(p.y)) * 0.6 + 0.004;
		float inside = step(abs(lim.x), lim.y);
		float fade = clamp(1.3 - s * 6.0, 0.35, 1.0);
		mark = max(mark, inside * band(along, 6.6, 9.2, s) * band(abs(fract(x) - 0.5), -1.0, 0.27, s) * step(abs(x), 5.0) * fade);
		float ahead = (ns ? g.y : -g.x) * x; // la mano derecha frena antes de la senda
		mark = max(mark, inside * band(along, 10.1, 10.5, s) * step(0.0, ahead) * step(abs(x), 4.9) * step(0.25, abs(x)));
		yel = inside * band(abs(x), -1.0, 0.07, s * 0.8) * (along < 24.0 ? step(10.1, along) : step(fract(along / 6.0), 0.5));
		e = along < 5.5 ? 5.5 : 5.5 - abs(x);
	}
	vec3 big = texture(mask, p * 0.021).rgb;
	vec3 mid = texture(mask, p * 0.13).rgb;
	float ruts = exp(-pow((abs(abs(x) - width * 0.25) - 0.75) / 0.34, 2.0)) * smoothstep(3.0, 9.0, along); // por donde pisan las ruedas
	vec3 grav = texture(rip_c, p * 0.42).rgb;
	vec2 gn = texture(rip_n, p * 0.42).rg * 2.0 - 1.0;
	vec3 col; vec2 n; float rough; float alpha = 1.0;
	if (kind == 0) {
		float r = exp(-pow((abs(x) - 0.78) / 0.30, 2.0));
		vec3 dirt = grav * vec3(1.02, 0.84, 0.62);
		col = mix(dirt, vec3(0.30, 0.215, 0.13) * (0.75 + 0.5 * mid.g), r * 0.75);
		col = mix(col, vec3(0.17, 0.17, 0.07) * (0.6 + mid.g), smoothstep(0.45, 0.0, abs(x)) * smoothstep(0.35, 0.6, big.g) * 0.8);
		n = gn * (1.0 - r * 0.7);
		rough = 0.98;
		alpha = smoothstep(0.0, 0.9, e + (mid.r - 0.5) * 1.1);
	} else {
		vec3 a = texture(asf_c, p * 0.8).rgb;
		n = (texture(asf_n, p * 0.8).rg * 2.0 - 1.0) * 0.8;
		a = mix(vec3(dot(textureLod(asf_c, p, 12.0).rgb, vec3(0.333))), a, 0.7);
		col = a * (kind == 2 ? 0.95 : 1.12) * (0.78 + 0.5 * big.g);
		rough = 0.88;
		col *= 1.0 - 0.22 * ruts; rough -= 0.10 * ruts;
		// Parches y grietas selladas
		vec2 pg = p / 11.0; vec2 cell = floor(pg);
		vec3 h = fract(sin(vec3(dot(cell, vec2(12.98, 78.23)), dot(cell, vec2(39.35, 11.14)), dot(cell, vec2(73.16, 52.24)))) * 43758.5);
		vec2 pb = abs((fract(pg) - 0.3 - 0.4 * h.yz) * 11.0) - vec2(0.5 + 1.3 * h.y, 0.5 + 1.1 * h.z);
		float pd = max(pb.x, pb.y); float pf = fwidth(pd) + 0.01;
		float patched = step(0.84, h.x) * step(abs(x), width * 0.5 - 0.5);
		col *= 1.0 - 0.20 * patched * smoothstep(pf, -pf, pd); // bacheo
		col *= 1.0 - 0.45 * patched * smoothstep(0.022 + pf, 0.022, abs(pd)) * clamp(1.3 - pf * 6.0, 0.0, 1.0); // junta de brea
		float ck = abs(texture(mask, p * 0.085 + 0.3).r - 0.5);
		float crack = smoothstep(0.016, 0.0, ck) * smoothstep(0.58, 0.72, big.r);
		col *= 1.0 - 0.6 * crack;
		float stain = smoothstep(0.6, 0.8, mid.g) * smoothstep(0.7, 0.0, abs(abs(x) - width * 0.25));
		col *= 1.0 - 0.25 * stain;
		float gone = 0.35 * smoothstep(0.45, 0.75, mid.r) + 0.12;
		float px = fwidth(x) * 0.7;
		if (kind == 2) {
			float side = smoothstep(0.065 + px, 0.065 - px, abs(e - 0.45));
			float dash = smoothstep(0.065 + px, 0.065 - px, abs(x)) * step(fract(UV.y), 0.45);
			col = mix(col, vec3(0.62, 0.60, 0.55), side * (1.0 - gone));
			col = mix(col, vec3(0.66, 0.43, 0.06), dash * (1.0 - gone));
			float edge = smoothstep(0.32, 0.05, e + (mid.r - 0.5) * 0.25); // banquina de ripio que se mete
			col = mix(col, grav * vec3(0.92, 0.86, 0.76), edge); n = mix(n, gn, edge); rough = mix(rough, 0.97, edge);
			alpha = smoothstep(0.0, 0.12, e + (mid.r - 0.5) * 0.1);
		} else {
			col = mix(col, vec3(0.20, 0.17, 0.13), smoothstep(0.5, 0.0, e) * 0.5); // tierra contra el cordón
			float worn = 1.0 - gone - 0.35 * ruts;
			col = mix(col, vec3(0.60, 0.59, 0.55), mark * worn);
			col = mix(col, vec3(0.62, 0.41, 0.07), yel * (1.0 - gone));
			if (along < 90.0) { // tapas de inspección y sumideros junto al cordón
				vec2 lid = vec2(x - 1.9, along - 21.0); float lr = length(lid); float lf = fwidth(lr) + 0.004;
				float grid = step(0.5, fract(lid.x * 9.0)) * step(0.5, fract(lid.y * 9.0)) * clamp(1.4 - lf * 14.0, 0.0, 1.0);
				col = mix(col, vec3(0.13, 0.125, 0.12) * (1.0 + 0.9 * grid), smoothstep(0.36 + lf, 0.36 - lf, lr));
				col *= 1.0 - 0.7 * smoothstep(0.03 + lf, 0.03, abs(lr - 0.37));
				vec2 dr = abs(vec2(abs(x) - 5.18, along - 12.6)) - vec2(0.24, 0.5); float dd = max(dr.x, dr.y);
				float slot = mix(0.45, step(0.5, fract(along * 11.0)), clamp(1.4 - fwidth(along) * 16.0, 0.0, 1.0));
				col = mix(col, mix(vec3(0.02), vec3(0.16, 0.155, 0.15), slot), smoothstep(0.01, -0.01, dd));
			}
		}
	}
	float d = 1.0 - smoothstep(25.0, 90.0, length(VERTEX));
	vec3 nw = normalize(vec3(n.x * d * 0.9, 1.0, n.y * d * 0.9));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = col; ROUGHNESS = rough; SPECULAR = 0.35;
}
