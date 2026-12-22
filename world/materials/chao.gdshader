shader_type spatial;
// Chão estilizado: a textura do bloco (repetida) com manchas grandes pelo mundo (terra mais
// escura, poeira mais clara, mofo puxando pro verde) e um granulado fino. Tudo calculado na
// posição do mundo, então as manchas continuam de um bloco para o outro sem emenda.

uniform sampler2D base_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 uv_scale = vec2(4.0, 4.0);
uniform float patch_strength = 0.28;
uniform vec3 dark_tint : source_color = vec3(0.55, 0.48, 0.4);
uniform vec3 light_tint : source_color = vec3(1.12, 1.08, 0.98);
uniform vec3 moss_tint : source_color = vec3(0.78, 0.92, 0.62);
uniform float grain = 0.08;
// Cor média do chão de cada bloco do mundo (1 pixel por bloco de 64 m), para misturar com os
// vizinhos: a troca de área vira uma faixa irregular, sem linha reta na divisa.
uniform sampler2D blend_map : source_color, filter_nearest, repeat_disable;
uniform vec2 blend_origin = vec2(0.0);
uniform vec2 blend_size = vec2(1.0);
uniform float chunk_size = 64.0;
// Cor média da textura do bloco, em cor linear (a textura chega linear no shader).
uniform vec3 own_color = vec3(0.2);

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 4; i++) {
		value += amplitude * noise(p);
		p *= 2.03;
		amplitude *= 0.5;
	}
	return value;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 chunk_color(vec2 cell) {
	vec2 c = clamp(cell - blend_origin, vec2(0.0), blend_size - 1.0);
	return texelFetch(blend_map, ivec2(c), 0).rgb;
}

void fragment() {
	vec2 p = world_pos.xz;
	// Detalhe da textura do bloco (claro/escuro), pintado com a cor misturada dos vizinhos.
	vec3 detail = texture(base_texture, UV * uv_scale).rgb / max(own_color, vec3(0.02));
	vec2 warp = vec2(fbm(p * 0.03 + 5.0), fbm(p * 0.03 + 91.0)) - 0.5;
	vec2 g = (p + warp * 44.0) / chunk_size - 0.5;
	vec2 cell = floor(g);
	vec2 f = smoothstep(0.2, 0.8, g - cell);
	vec3 mixed = mix(mix(chunk_color(cell), chunk_color(cell + vec2(1.0, 0.0)), f.x),
			mix(chunk_color(cell + vec2(0.0, 1.0)), chunk_color(cell + vec2(1.0, 1.0)), f.x), f.y);
	vec3 color = clamp(detail, vec3(0.0), vec3(2.0)) * mixed;
	// Manchas grandes (~15 m) e médias (~4 m).
	float big = fbm(p * 0.065);
	float mid = fbm(p * 0.25 + 17.0);
	float shade = smoothstep(0.3, 0.7, big * 0.7 + mid * 0.3);
	color *= mix(dark_tint, light_tint, shade) * patch_strength + vec3(1.0 - patch_strength);
	float moss = smoothstep(0.55, 0.75, fbm(p * 0.11 + 40.0));
	color *= mix(vec3(1.0), moss_tint, moss * patch_strength * 1.6);
	// Granulado fino (pedrisco, poeira).
	float fine = noise(p * 6.0) * 0.6 + noise(p * 17.0) * 0.4;
	color *= 1.0 + (fine - 0.5) * grain * 2.0;
	ALBEDO = color;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
