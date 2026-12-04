// One row of RGB slices per fighter. The hardware interpolates red and green.
uniform sampler2D color_ramps : filter_linear, repeat_disable;
uniform int alternate_fighter = -1;

vec4 costume_color(vec4 painted) {
	if (alternate_fighter < 0) {
		return painted;
	}
	vec3 cell = clamp(painted.rgb, vec3(0.0), vec3(1.0)) * 31.0;
	float blue = floor(cell.b);
	vec2 pixel = vec2(blue * 32.0 + cell.r + 0.5, float(alternate_fighter) * 32.0 + cell.g + 0.5);
	vec2 uv = pixel / vec2(1024.0, 192.0);
	vec3 low = texture(color_ramps, uv).rgb;
	vec3 high = texture(color_ramps, uv + vec2(min(1.0, 31.0 - blue) / 32.0, 0.0)).rgb;
	return vec4(mix(low, high, fract(cell.b)), painted.a);
}
