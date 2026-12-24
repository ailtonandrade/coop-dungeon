shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Coluna de fumaça: abre e entorta para o lado do vento conforme sobe.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
instance uniform float fase = 0.0;

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - middle;
	vec3 side = normalize(vec3(to_eye.z, 0.0, -to_eye.x) + vec3(0.0001, 0.0, 0.0));
	float wide = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	vec3 at = middle + side * VERTEX.x * wide + vec3(VERTEX.y * VERTEX.y * tall * 0.22, VERTEX.y * tall, VERTEX.y * VERTEX.y * tall * 0.10);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float h = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float t = TIME;
	x += (texture(ruido, vec2(fase, h * 0.35 - t * 0.05)).r - 0.5) * 0.9 * h;
	float puff = texture(ruido, vec2(x * 0.22 + fase, h * 0.75 - t * 0.11)).g * 0.65 + texture(ruido, vec2(x * 0.6 - fase, h * 1.7 - t * 0.19)).b * 0.45;
	float wide = mix(0.14, 0.85, h);
	float a = smoothstep(wide, wide * 0.15, abs(x)) * smoothstep(0.30, 0.75, puff) * smoothstep(0.0, 0.10, h) * smoothstep(1.0, 0.45, h);
	ALBEDO = mix(vec3(0.030, 0.027, 0.025), vec3(0.16, 0.145, 0.125), h * 0.8 + puff * 0.2);
	ALPHA = a * 0.62;
}
