shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
// Céu: duas camadas de nuvem de poluição, sol velado, brilho no horizonte (a mesma cor da neblina:
// o chão some dentro do céu, sem linha) e a silhueta da Cidade Alta com a torre da Sinapse.
// As cores vêm do relógio (world/day_night.gd). Desenhado no infinito, em volta da câmera.

uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 alto : source_color = vec3(0.3);
uniform vec3 horizonte : source_color = vec3(0.4);
uniform vec3 sol_cor : source_color = vec3(1.0, 0.8, 0.6);
uniform vec3 sol_direcao = vec3(0.0, 0.5, 0.5);
uniform float sol_forca = 0.8;
uniform float noite = 0.0;
uniform float chuva = 0.0;
// Direção (radianos) do meio da Cidade Alta.
uniform float cidade = 0.75;

varying vec3 dir;

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

void vertex() {
	dir = VERTEX;
	mat4 look = VIEW_MATRIX;
	look[3] = vec4(0.0, 0.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * look * vec4(VERTEX * 50.0, 1.0);
	// O mais longe possível (cada renderizador conta a profundidade de um jeito).
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	POSITION.z = POSITION.w * -0.99999;
#else
	POSITION.z = POSITION.w * 0.00001;
#endif
}

// Prédio: altura (tangente do ângulo) da coluna `x` da silhueta.
float tower(float x, float seed, float low, float high) {
	float id = floor(x);
	float f = fract(x);
	float h = mix(low, high, pow(hash(id + seed), 2.2));
	float broken = hash(id * 3.1 + seed) > 0.6 ? 0.18 * h * floor(f * 4.0) / 4.0 : 0.0;
	float gap = hash(id * 7.7 + seed);
	return f < 0.08 + gap * 0.12 ? low * 0.5 : h - broken;
}

void fragment() {
	vec3 d = normalize(dir);
	float up = max(d.y, 0.0);
	vec3 sun = normalize(sol_direcao);
	float facing = max(dot(d, sun), 0.0);
	vec3 color = mix(horizonte, alto, smoothstep(0.02, 0.55, up));
	// Claridade em volta do sol, espalhada pela fumaça.
	color += sol_cor * sol_forca * (0.30 * pow(facing, 5.0) + 0.45 * pow(facing, 60.0)) * (1.0 - 0.75 * chuva);

	// Nuvens: chapa plana no alto, correndo devagar.
	vec2 plane = d.xz / (up + 0.13);
	float t = TIME;
	vec4 a = texture(ruido, plane * 0.055 + vec2(t * 0.0011, t * 0.0004));
	vec4 b = texture(ruido, plane * 0.19 + vec2(t * 0.0021, -t * 0.0007));
	vec4 c = texture(ruido, plane * 0.61 - vec2(t * 0.0030, t * 0.0010));
	float mass = a.r * 0.60 + b.g * 0.28 + c.b * 0.16;
	float cloud = smoothstep(0.42 - 0.20 * chuva, 0.72 - 0.15 * chuva, mass);
	// Relevo: a borda virada para o sol é clara, a barriga é escura.
	float thick = smoothstep(0.50, 0.95, mass);
	vec3 lit = mix(alto * 1.25, sol_cor * (0.35 + 0.55 * sol_forca), 0.35 + 0.45 * pow(facing, 3.0));
	vec3 belly = mix(alto, horizonte, 0.35) * mix(0.62, 0.45, chuva);
	vec3 cloud_color = mix(lit, belly, thick * 0.85);
	color = mix(color, cloud_color, cloud * smoothstep(0.015, 0.22, up) * 0.88);

	// Disco do sol atrás da fumaça.
	float disc = smoothstep(0.99935, 0.99965, facing) * (1.0 - cloud * 0.75) * (1.0 - chuva);
	color += sol_cor * disc * (0.5 + sol_forca) * 1.2;

	// Cidade Alta: três fundos de prédio, cada um mais apagado, só num pedaço do horizonte.
	float turn = atan(d.x, -d.z);
	float away = abs(mod(turn - cidade + PI, TAU) - PI);
	float arc = smoothstep(1.45, 0.45, away);
	float level = d.y / max(length(d.xz), 0.001);
	if (arc > 0.0 && level < 0.42) {
		for (int i = 2; i >= 0; i--) {
			float k = float(i);
			float x = turn * (34.0 + 13.0 * k) + k * 37.0;
			float top = tower(x, k * 17.0, 0.010, 0.085 + 0.035 * k) * arc;
			float haze = 0.42 + 0.20 * k - 0.10 * noite;
			vec3 wall = mix(alto * 0.35, horizonte, haze);
			float inside = step(level, top);
			color = mix(color, wall, inside);
			// Janelas ainda acesas lá em cima, onde tem luz.
			vec2 pane = vec2(x * 9.0, level * 620.0);
			float on = step(0.93, hash(floor(pane.x) * 1.7 + floor(pane.y) * 13.1 + k * 5.0)) * step(0.35, fract(pane.x)) * step(0.45, fract(pane.y));
			color += inside * on * step(0.006, level) * mix(0.05, 0.75, noite) * vec3(1.0, 0.72, 0.36) * (1.0 - 0.25 * k);
		}
		// Torre da Sinapse: agulha com três lâminas e a luz no alto.
		float side = (mod(turn - cidade + PI, TAU) - PI);
		float w = abs(side);
		float body = 0.034 - 0.060 * level;
		float needle = step(w, max(body, 0.0020)) * step(level, 0.40);
		float slit = step(abs(w - body * 0.45), 0.0012) * step(level, 0.33);
		color = mix(color, mix(alto * 0.28, horizonte, 0.40 - 0.12 * noite), needle);
		color += needle * slit * vec3(0.10, 0.75, 0.80) * mix(0.10, 0.9, noite);
		float pulse = 0.55 + 0.45 * sin(TIME * 1.3);
		color += vec3(1.0, 0.12, 0.22) * smoothstep(0.012, 0.0, length(vec2(side, level - 0.40))) * pulse * mix(0.6, 1.6, noite);
	}
	// Colunas de fumaça ao longe.
	for (int i = 0; i < 3; i++) {
		float at = 2.3 + float(i) * 1.35;
		float x = mod(turn - at + PI, TAU) - PI;
		float bend = x - level * level * 1.1 - (texture(ruido, vec2(level * 1.3 - t * 0.010, float(i) * 0.31)).r - 0.5) * 0.12 * smoothstep(0.0, 0.25, level);
		float wide = 0.012 + level * 0.16;
		float puff = smoothstep(wide, wide * 0.25, abs(bend)) * smoothstep(0.50, 0.10, level);
		puff *= 0.55 + 0.45 * texture(ruido, vec2(bend * 3.0, level * 2.2 - t * 0.012)).b;
		color = mix(color, mix(alto * 0.35, horizonte, 0.30), puff * 0.75);
		color += vec3(1.0, 0.34, 0.08) * smoothstep(0.05, 0.0, abs(x)) * smoothstep(0.035, 0.0, level) * mix(0.10, 0.55, noite);
	}
	// Perto do horizonte tudo vira a cor da neblina.
	color = mix(color, horizonte, smoothstep(0.030, -0.004, d.y) * 0.85);
	color = mix(color, horizonte, step(d.y, -0.004));
	ALBEDO = color;
}
