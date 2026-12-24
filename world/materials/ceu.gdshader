shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
// Céu: duas camadas de nuvem de poluição, sol velado e brilho no horizonte (a mesma cor da neblina: o
// chão some dentro do céu, sem linha). Nada de prédio pintado ao fundo: o mapa acaba onde acaba.
// As cores vêm do relógio (world/day_night.gd). Desenhado no infinito, em volta da câmera.

uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 alto : source_color = vec3(0.3);
uniform vec3 horizonte : source_color = vec3(0.4);
uniform vec3 sol_cor : source_color = vec3(1.0, 0.8, 0.6);
uniform vec3 sol_direcao = vec3(0.0, 0.5, 0.5);
uniform float sol_forca = 0.8;
uniform float chuva = 0.0;

varying vec3 dir;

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

	// Perto do horizonte tudo vira a cor da neblina.
	color = mix(color, horizonte, smoothstep(0.030, -0.004, d.y) * 0.85);
	color = mix(color, horizonte, step(d.y, -0.004));
	ALBEDO = color;
}
