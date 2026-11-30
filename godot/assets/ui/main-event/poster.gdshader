shader_type canvas_item;
render_mode unshaded;

uniform float push : hint_range(0.0,0.1) = 0.0;
uniform float ink_amount : hint_range(0.0,1.0) = 1.0;
varying vec4 tint;
void vertex() { tint = COLOR; }

void fragment() {
	vec2 pivot = vec2(.72,.43);
	vec2 pos = pivot + (UV-pivot)/(1.0+push);
	vec3 art = texture(TEXTURE,pos).rgb;
	// Leave the fighters' paint and guild colours intact. The print darkens under its type.
	float margin = 1.0-smoothstep(.22,.52,UV.x);
	vec3 navy = mix(vec3(.036,.054,.098),vec3(.055,.070,.135),UV.y);
	art = mix(art,navy,margin*.85*ink_amount);
	float foot = smoothstep(.68,1.04,UV.y);
	art = mix(art,vec3(.023,.032,.060),foot*.85*ink_amount);
	COLOR = vec4(art,1.0)*tint;
}
