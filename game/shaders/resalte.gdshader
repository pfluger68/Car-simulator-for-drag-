shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled;
// Contorno amarillo suave para la pieza elegida.
void fragment() {
	float edge = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5); // sin el tope salían manchas blancas
	ALBEDO = vec3(1.0, 0.62, 0.08);
	ALPHA = 0.018 + edge * 0.45 * (0.8 + 0.2 * sin(TIME * 4.0));
}
