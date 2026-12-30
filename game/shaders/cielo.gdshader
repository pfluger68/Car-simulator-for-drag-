shader_type sky;
// Cielo con nubes, sol, luna y estrellas.
uniform vec3 top : source_color = vec3(0.2, 0.4, 0.7);
uniform vec3 low : source_color = vec3(0.8, 0.85, 0.88);
uniform vec3 ground_far : source_color = vec3(0.5, 0.5, 0.4);
uniform vec3 ground_near : source_color = vec3(0.4, 0.36, 0.26);
uniform vec3 cloud_lit : source_color = vec3(1.0);
uniform vec3 cloud_dark : source_color = vec3(0.55, 0.6, 0.68);
uniform float cover = 0.52;
uniform float night = 0.0;
uniform vec2 drift = vec2(0.0);
uniform sampler2D noise : repeat_enable, filter_linear;
uniform sampler2D stars : filter_linear;
float cloud(vec2 p) {
	return textureLod(noise, p, 0.0).r * 0.62 + textureLod(noise, p * 3.1 + 0.4, 0.0).r * 0.26 + textureLod(noise, p * 9.7 + 0.1, 0.0).r * 0.12;
}
void sky() {
	vec3 d = EYEDIR;
	vec3 sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	vec3 sc = LIGHT0_ENABLED ? LIGHT0_COLOR * LIGHT0_ENERGY : vec3(0.0);
	if (d.y > -0.004) {
		float y = max(d.y, 0.0);
		vec3 col = mix(low, top, pow(y, 0.42));
		float m = max(dot(d, sun), 0.0);
		col += sc * (pow(m, 7.0) * 0.10 + pow(m, 90.0) * 0.28) * (1.0 - night);
		col += texture(stars, SKY_COORDS).rrr * night * 0.9 * smoothstep(0.02, 0.2, y);
		vec2 p = d.xz / (y + 0.10) * 0.085 + drift;
		float n = cloud(p);
		float k = smoothstep(cover, cover + 0.16, n) * smoothstep(0.0, 0.10, y);
		float thick = clamp((n - cover) * 3.2, 0.0, 1.0);
		float lit = clamp(0.62 + (n - cloud(p + sun.xz * 0.012)) * 5.0 - thick * 0.45, 0.0, 1.0);
		vec3 cc = mix(cloud_dark, cloud_lit, lit) + sc * pow(m, 12.0) * 0.25 * (1.0 - thick) * (1.0 - night);
		col = mix(col, cc, k * 0.93);
		float disc = smoothstep(0.99985, 0.99993, m);
		col += (sc * 14.0 * (1.0 - night) + vec3(0.9, 0.92, 1.0) * 1.6 * smoothstep(0.6, 1.0, night)) * disc * (1.0 - k * 0.9);
		COLOR = col;
	} else COLOR = mix(ground_far, ground_near, pow(-d.y, 0.4));
}
