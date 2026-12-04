shader_type canvas_item;

uniform bool alternate_colors = false;
varying vec4 modulation;

void vertex() {
	modulation = COLOR;
}

void fragment() {
	vec4 painted = texture(TEXTURE,UV);
	vec3 c = painted.rgb;
	// Green tags an exposed Alloy sprite, blue an invincible one. Other art
	// samples the default white map and keeps its own material response.
	vec3 marker = texture(SPECULAR_SHININESS_TEXTURE, UV).rgb;
	if (alternate_colors) {
		float spread = c.r - min(c.g,c.b);
		float sat = spread / max(c.r,0.001);
		float hue = (c.g-c.b) / max(spread * 6.0,0.001);
		// Forge cloth is a saturated orange. Skin, warm leather and brass share
		// its hue but use a substantially less saturated pigment.
		bool apprentice = max(marker.g, marker.b) - marker.r > 0.5;
		float pigment = apprentice ? smoothstep(0.62,0.78,sat) : smoothstep(0.79,0.89,sat);
		float cloth = pigment * smoothstep(0.036,0.055,hue)
			* (1.0-smoothstep(0.089,0.115,hue)) * smoothstep(0.32,0.58,c.r);
		vec3 blue = mix(vec3(0.10,0.32,0.40),vec3(0.34,0.72,0.75),c.r) * c.r;
		c = mix(c, blue, cloth);
	}
	if (marker.b - marker.r > 0.5) {
		float value = dot(c, vec3(0.299, 0.587, 0.114));
		c = mix(vec3(value), c, 0.22) * 0.88;
	}
	COLOR = vec4(c, painted.a) * modulation;
}
