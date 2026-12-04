shader_type canvas_item;

varying vec4 modulation;

void vertex() {
	modulation = COLOR;
}

void fragment() {
	vec4 painted = texture(TEXTURE,UV);
	vec3 c = painted.rgb;
	float spread = c.r - min(c.g,c.b);
	float sat = spread / max(c.r,0.001);
	float hue = (c.g-c.b) / max(spread * 6.0,0.001);
	// Forge cloth is a saturated orange. Skin, warm leather and brass share
	// its hue but use a substantially less saturated pigment.
	float cloth = smoothstep(0.79,0.89,sat) * smoothstep(0.036,0.055,hue)
		* (1.0-smoothstep(0.089,0.115,hue)) * smoothstep(0.32,0.58,c.r);
	vec3 blue = mix(vec3(0.10,0.32,0.40),vec3(0.34,0.72,0.75),c.r) * c.r;
	COLOR = vec4(mix(c,blue,cloth),painted.a) * modulation;
}
