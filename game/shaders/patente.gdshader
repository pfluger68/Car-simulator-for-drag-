shader_type spatial;
// Patente: una de las 32 de patentes.webp, adelante y atrás. Lo que no es patente queda liso.
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;
uniform float front = 0.4; // altura del centro
uniform float back = 0.5;
uniform int num = 0;
varying vec3 p; varying vec3 n0;
void vertex() { p = VERTEX; n0 = NORMAL; }
void fragment() {
	vec2 u = vec2(p.x * sign(p.z) / 0.40 + 0.5, 0.5 - (p.y - (p.z > 0.0 ? front : back)) / 0.13);
	vec2 c = (vec2(float(num % 4), float(num / 4)) + clamp(u, 0.01, 0.99)) / vec2(4.0, 8.0);
	vec3 t = textureGrad(sheet, c, dFdx(u) / vec2(4.0, 8.0), dFdy(u) / vec2(4.0, 8.0)).rgb;
	float on = step(0.0, u.x) * step(u.x, 1.0) * step(0.0, u.y) * step(u.y, 1.0) * step(0.5, abs(n0.z));
	ALBEDO = mix(vec3(0.66, 0.65, 0.60), t, on) * 0.85;
	ROUGHNESS = 0.4; SPECULAR = 0.4;
}
