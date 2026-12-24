shader_type spatial;
// Líquido dos tanques do laboratório: turvo, aceso por dentro, com bolhas subindo.
render_mode unshaded, cull_back, shadows_disabled;

uniform vec3 cor : source_color = vec3(0.16, 0.62, 0.36);
uniform float forca = 1.0;

varying vec3 local;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	float turn = atan(local.z, local.x) * 5.0;
	float bubbles = 0.0;
	for (int i = 0; i < 2; i++) {
		float size = 4.0 + float(i) * 4.0;
		vec2 at = vec2(turn * size * 0.25, local.y * size - TIME * (0.9 + float(i) * 0.5));
		vec2 cell = floor(at);
		float pick = hash(cell + float(i) * 17.0);
		vec2 inside = fract(at) - 0.5 - (vec2(pick, hash(cell.yx)) - 0.5) * 0.5;
		bubbles += step(0.86, pick) * smoothstep(0.16, 0.08, length(inside));
	}
	float edge = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	float murk = 0.75 + 0.25 * sin(local.y * 3.0 + TIME * 0.5 + turn * 0.4);
	ALBEDO = cor * forca * (0.45 + 0.75 * edge) * murk + vec3(0.35, 0.55, 0.42) * bubbles * 0.5;
	ALPHA = clamp(0.42 + 0.45 * edge + bubbles * 0.3, 0.0, 0.92);
}
