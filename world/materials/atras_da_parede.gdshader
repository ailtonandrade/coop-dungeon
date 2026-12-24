shader_type spatial;
// O herói visto através do que tapa ele na câmera isométrica. Entra por cima das peças do corpo
// (material_overlay) e só pinta onde há algo sólido bem na frente dele: o que tapa continua inteiro e o
// que mais estiver atrás continua escondido.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform sampler2D profundidade : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 cor : source_color = vec4(0.3, 0.6, 1.0, 1.0);
uniform float forca = 0.0;
// Distância (m) entre o corpo e o que está na frente: menos que isto é o próprio corpo (braço, mochila).
uniform float folga = 0.7;

void fragment() {
	vec3 na_tela = vec3(SCREEN_UV, texture(profundidade, SCREEN_UV).r);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	na_tela = na_tela * 2.0 - 1.0;
#else
	na_tela.xy = na_tela.xy * 2.0 - 1.0;
#endif
	vec4 ponto = INV_PROJECTION_MATRIX * vec4(na_tela, 1.0);
	if (ponto.z / ponto.w - VERTEX.z < folga) {
		discard;
	}
	// Luz de cima e da câmera, para o corpo ter volume e não virar mancha.
	vec3 cima = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float luz = 0.30 + 0.35 * max(dot(NORMAL, cima), 0.0) + 0.45 * max(dot(NORMAL, VIEW), 0.0);
	ALBEDO = mix(vec3(0.62, 0.60, 0.55), cor.rgb, 0.45) * luz;
	ALPHA = forca;
}
