shader_type spatial;
render_mode diffuse_lambert;
// Mar contaminado: água grossa e escura, película de óleo, espuma encardida na beira da praia.

uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec4 limites = vec4(-64.0, -64.0, 384.0, 256.0);
// Distância (m) da borda do mapa até a linha da água.
uniform float praia = 18.0;
uniform vec3 fundo : source_color = vec3(0.055, 0.075, 0.055);
// Cor do horizonte (vem do relógio): é o que a água espelha de longe.
uniform vec3 ceu : source_color = vec3(0.4);
uniform vec3 raso : source_color = vec3(0.19, 0.20, 0.10);

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz;
	float t = TIME;
	vec4 a = texture(ruido, p / 23.0 + vec2(t * 0.013, t * 0.008));
	vec4 b = texture(ruido, p / 9.0 - vec2(t * 0.021, -t * 0.012));
	vec4 c = texture(ruido, p / 71.0 + vec2(-t * 0.002, t * 0.003));
	vec2 middle = limites.xy + limites.zw * 0.5;
	vec2 q = abs(p - middle) - limites.zw * 0.5;
	float shore = length(max(q, vec2(0.0))) - praia;
	float swell = sin(shore * 0.55 + t * 0.55 + (a.r - 0.5) * 6.0);
	vec3 color = mix(raso, fundo, smoothstep(-2.0, 16.0, shore));
	color *= 0.75 + 0.5 * a.g;
	// Óleo: manchas lisas com brilho de arco-íris sujo.
	float oil = smoothstep(0.58, 0.72, c.r * 0.7 + a.b * 0.3);
	vec3 rainbow = 0.5 + 0.5 * cos(6.28 * (vec3(0.0, 0.33, 0.67) + c.g * 3.0 + a.r));
	color = mix(color, color * 0.5 + rainbow * 0.045, oil);
	// Espuma: faixa que avança e recua, e restos boiando.
	float edge = shore + swell * 0.9 + (b.b - 0.5) * 3.0;
	float foam = smoothstep(2.6, 0.2, abs(edge)) * smoothstep(0.42, 0.62, b.g * 0.6 + a.b * 0.4);
	// Nata boiando em fiapos.
	foam += smoothstep(0.56, 0.80, c.a * 0.55 + a.a * 0.30 + b.r * 0.15) * smoothstep(0.35, 0.65, b.a) * 0.45;
	color = mix(color, vec3(0.40, 0.39, 0.27), clamp(foam, 0.0, 1.0) * 0.75);
	vec3 n = normalize(vec3((a.r - 0.5) + (b.r - 0.5) * 0.7 + cos(shore * 0.55 + t * 0.55) * 0.05, 1.5 + oil * 2.5, (a.g - 0.5) + (b.g - 0.5) * 0.7));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float slant = pow(1.0 - clamp(dot(normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz), VIEW), 0.0, 1.0), 4.0);
	ALBEDO = color * (1.0 - slant * 0.7);
	ROUGHNESS = mix(mix(0.16, 0.06, oil), 0.8, clamp(foam, 0.0, 1.0));
	SPECULAR = 0.55;
	// Doente: a beira brilha de leve no escuro.
	EMISSION = ceu * slant * 0.55 * (1.0 - clamp(foam, 0.0, 1.0) * 0.6) + vec3(0.020, 0.030, 0.008) * smoothstep(6.0, 0.0, abs(shore)) * (0.5 + b.g);
}
