shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Labareda: uma chapa que vira para a câmera só no eixo vertical; o ruído sobe e recorta as línguas.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
instance uniform float fase = 0.0;

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - middle;
	vec3 side = normalize(vec3(to_eye.z, 0.0, -to_eye.x) + vec3(0.0001, 0.0, 0.0));
	float wide = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	vec3 at = middle + side * VERTEX.x * wide + vec3(0.0, VERTEX.y * tall, 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float h = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float t = TIME + fase * 7.0;
	vec2 warp = texture(ruido, vec2(UV.x * 0.35 + fase, h * 0.22 - t * 0.42)).rg - 0.5;
	x += warp.x * 1.1 * h;
	float n = texture(ruido, vec2(x * 0.22 + fase * 1.7, h * 0.28 - t * 0.62)).g;
	float fine = texture(ruido, vec2(x * 0.60 - fase, h * 0.75 - t * 1.05)).b;
	float body = 1.0 - abs(x) / mix(0.80, 0.16, h);
	float f = body * 0.9 + (n * 0.75 + fine * 0.45 - 0.62) * (0.45 + h * 1.5) - h * 0.42;
	float a = smoothstep(0.02, 0.34, f) * smoothstep(0.0, 0.07, h) * smoothstep(1.0, 0.75, h);
	vec3 color = mix(vec3(0.75, 0.09, 0.01), vec3(1.0, 0.40, 0.06), smoothstep(0.1, 0.45, f));
	color = mix(color, vec3(1.0, 0.82, 0.42), smoothstep(0.45, 0.95, f - h * 0.25));
	ALBEDO = color * a * 1.25;
}
