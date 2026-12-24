shader_type spatial;
render_mode diffuse_lambert;
// Chão do mundo: terra batida, laje quebrada onde é cidade e asfalto nas ruas do plano
// (world/cidade/plano.json, desenhado em chao_plano.png por tools/escultor/chao.py). Um material
// entra pelas frestas do outro pela altura (alfa da cor). Tudo na posição do mundo: não há emenda
// entre blocos. Ruído vem de textura (nada calculado por pixel). `wet` = chuva: poças e brilho.

uniform sampler2D terra_cor : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D terra_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D laje_cor : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D laje_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D asfalto_cor : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D asfalto_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D plano : filter_linear, repeat_disable;
// Os números vêm numa textura de 2 pixels (NatureDresser.set_ground), NUNCA em `uniform`: no OpenGL
// da Intel, com o sol sem sombra (qualidade Mínima e Baixa), um chão com uniform numérico deixava
// tudo o que é desenhado depois dele cinza chapado, conforme o ângulo da câmera.
// Pixel 0: canto e tamanho (m) do que o plano cobre. Pixel 1: chuva (0 a 1) e altura (m) em que a
// praia começa a ficar molhada do mar.
uniform sampler2D dados : filter_nearest, repeat_disable;

const float TILE = 8.0;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

float dashes(float along, float period, float fill) {
	return smoothstep(0.04, 0.0, abs(fract(along / period) - 0.5) - fill * 0.5);
}

float stripe(float d, float half_wide) {
	return smoothstep(half_wide + 0.02, half_wide - 0.02, d);
}

void fragment() {
	vec4 limites = texelFetch(dados, ivec2(0, 0), 0);
	vec2 agua = texelFetch(dados, ivec2(1, 0), 0).rg;
	float wet = agua.r;
	float mar = agua.g;
	vec2 p = world_pos.xz;
	vec2 uv = p / TILE;
	vec4 wide = texture(ruido, p / 61.0);
	vec4 mid = texture(ruido, p / 13.0);

	// Terra: a mesma textura em duas escalas esconde a repetição.
	vec4 dirt = texture(terra_cor, uv);
	vec3 far_dirt = texture(terra_cor, uv * 0.27 + 0.4).rgb;
	vec3 color = mix(dirt.rgb, far_dirt, 0.45);
	color *= mix(vec3(0.66, 0.62, 0.60), vec3(1.16, 1.12, 1.02), smoothstep(0.25, 0.75, wide.r * 0.65 + mid.g * 0.35));
	// Mato seco, morto, em manchas.
	color = mix(color, color * vec3(0.80, 0.82, 0.66), smoothstep(0.55, 0.75, wide.a) * 0.7);
	vec3 bump = texture(terra_normal, uv).xyz * 2.0 - 1.0;
	float height = dirt.a;
	float rough = 0.96;

	vec2 at = (p - limites.xy) / limites.zw;
	vec4 plan = vec4(1.0, 1.0, 1.0, 0.0);
	if (all(greaterThan(at, vec2(0.0))) && all(lessThan(at, vec2(1.0)))) {
		plan = texture(plano, at);
	}
	float edge = (plan.r - 0.5) * 16.0;

	vec4 slab = texture(laje_cor, uv);
	float town = smoothstep(0.42, 0.62, plan.a + (slab.a - 0.5) * 0.35 + (mid.b - 0.5) * 0.35);
	if (town > 0.0) {
		vec3 slab_color = slab.rgb * mix(0.72, 1.12, wide.g);
		color = mix(color, slab_color, town);
		bump = mix(bump, texture(laje_normal, uv).xyz * 2.0 - 1.0, town);
		height = mix(height, slab.a, town);
	}
	float road = smoothstep(0.06, -0.06, edge);
	if (road > 0.0) {
		vec4 tar = texture(asfalto_cor, uv);
		vec3 tar_color = mix(vec3(dot(tar.rgb, vec3(0.33))), tar.rgb, 0.45) * vec3(0.84, 0.88, 0.95) * mix(0.72, 1.15, wide.r);
		// Trilho de pneu escurece duas faixas por mão.
		float lane_x = plan.g * 16.0;
		float lane_z = plan.b * 16.0;
		float middle = min(lane_x, lane_z);
		tar_color *= 1.0 - 0.13 * (stripe(abs(middle - 1.5), 0.3) + stripe(abs(middle - 3.2), 0.3)) * mid.g;
		// Pintura velha: eixo amarelo tracejado, bordas brancas, faixa de pedestre nas esquinas.
		float crossing = step(max(lane_x, lane_z), 12.0);
		float near_corner = step(max(lane_x, lane_z), 8.6);
		float center = max(stripe(lane_x, 0.145) * dashes(p.x, 6.0, 0.5), stripe(lane_z, 0.145) * dashes(p.y, 6.0, 0.5));
		center *= 1.0 - near_corner;
		float side = stripe(abs(edge + 0.55), 0.06) * (1.0 - near_corner);
		float zebra = stripe(abs(max(lane_x, lane_z) - 7.2), 1.2) * crossing * stripe(edge, -0.5);
		zebra *= dashes(lane_x > lane_z ? p.x : p.y, 1.0, 0.5);
		float worn = smoothstep(0.30, 0.62, tar.a * 0.5 + mid.b * 0.45 + wide.g * 0.35 - 0.12);
		tar_color = mix(tar_color, vec3(0.40, 0.27, 0.055), center * worn * 0.95);
		tar_color = mix(tar_color, vec3(0.44, 0.43, 0.40), max(side, zebra) * worn * 0.92);
		// Areia que o vento junta na sarjeta e em montes pela pista.
		float drift = smoothstep(0.56, 0.80, mid.r * 0.42 + wide.b * 0.12 + 0.42 * smoothstep(-1.3, 0.0, edge) + (dirt.a - tar.a) * 0.18);
		tar_color = mix(tar_color, dirt.rgb * 0.95, drift * 0.75);
		color = mix(color, tar_color, road);
		bump = mix(bump, texture(asfalto_normal, uv).xyz * 2.0 - 1.0, road * (1.0 - drift * 0.7));
		height = mix(height, tar.a, road);
		rough = mix(rough, 0.86, road);
	}
	// Molhado: chuva enche os fundos; perto do mar a areia escurece.
	float shore = smoothstep(mar + 1.6, mar + 0.3, world_pos.y + (mid.g - 0.5) * 0.5);
	float soak = max(wet, shore);
	float puddle = wet * smoothstep(0.52, 0.66, mid.r * 0.55 + wide.g * 0.45 + (0.5 - height) * 0.35);
	color *= 1.0 - 0.42 * soak;
	color = mix(color, color * vec3(0.42, 0.46, 0.40), puddle);
	rough = mix(mix(rough, 0.55, soak), 0.08, puddle);
	bump = mix(bump, vec3(0.0, 0.0, 1.0), puddle);

	vec3 n = normalize(world_normal);
	n = normalize(n + vec3(bump.x, 0.0, -bump.y) * 1.15);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = mix(0.25, 0.6, soak);
}
