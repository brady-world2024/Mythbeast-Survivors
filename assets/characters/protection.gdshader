shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.0);
uniform vec3 first_warning;
uniform vec3 second_warning;
varying vec2 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// Tint the inner edge only. No new opaque pixels outside the combat silhouette.
	vec2 step_uv = TEXTURE_PIXEL_SIZE * 4.0;
	float coverage = min(texture(TEXTURE, UV + vec2(step_uv.x, 0.0)).a,
			texture(TEXTURE, UV - vec2(step_uv.x, 0.0)).a);
	coverage = min(coverage, texture(TEXTURE, UV + vec2(0.0, step_uv.y)).a);
	coverage = min(coverage, texture(TEXTURE, UV - vec2(0.0, step_uv.y)).a);
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.95, 0.72), (1.0 - coverage) * strength);
	float danger = max(first_warning.z - distance(world_position, first_warning.xy),
			second_warning.z - distance(world_position, second_warning.xy));
	if (danger > 0.0) {
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.36, 0.14), 1.0 - coverage);
	}
}
