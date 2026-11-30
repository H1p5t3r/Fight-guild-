shader_type canvas_item;
render_mode unshaded;

uniform sampler2D obverse : source_color, filter_linear;
uniform sampler2D reverse_face : source_color, filter_linear;
uniform sampler2D emblem : source_color, filter_linear;
uniform float turn = 0.0;

float engraving(vec2 uv) {
	vec4 mark = texture(emblem, clamp(uv, vec2(0.0), vec2(1.0)));
	return mark.a * (1.0 - smoothstep(.12, .68, mark.r));
}

void fragment() {
	vec2 p = (UV - .5) * 2.28;
	float c = cos(turn);
	float s = sin(turn);
	float height = max(.001, abs(c));
	float lip = .085 * s * sign(c);
	float arc = sqrt(max(0.0, 1.0 - p.x * p.x));
	float half_face = height * arc;
	float edge_distance = min(1.0 - abs(p.x), half_face + abs(lip) - abs(p.y));
	float aa = max(.001, fwidth(p.x) * .85);
	float alpha = smoothstep(-aa, aa, edge_distance);
	float milling = .5 + .5 * cos(acos(clamp(p.x, -1.0, 1.0)) * 114.0);
	vec3 metal = mix(vec3(.26,.12,.048), vec3(.86,.57,.22), .33 + .40*milling + .23*arc);
	vec2 face_uv = .5 + .5 * vec2(p.x, (p.y - lip) / height);
	if (c < 0.0) { face_uv.y = 1.0 - face_uv.y; }
	vec2 safe_uv = clamp(face_uv, vec2(.002), vec2(.998));
	vec3 face = c >= 0.0 ? texture(obverse, safe_uv).rgb : texture(reverse_face, safe_uv).rgb;
	if (c >= 0.0) {
		vec2 mark_uv = (safe_uv - .5) / .72 + .5;
		float mark = engraving(mark_uv);
		float bevel = engraving(mark_uv + vec2(.004,.008)) - engraving(mark_uv - vec2(.004,.008));
		face = face * (1.0 - .50*mark) + bevel * vec3(.26,.17,.075);
	}
	float sweep = max(0.0, 1.0 - abs(p.x*.77 + p.y*.30 - s*.88) / .16);
	face = face*(.80+.20*height) + vec3(.17,.12,.052)*sweep*abs(s);
	float face_cover = smoothstep(-aa, aa, half_face - abs(p.y - lip));
	COLOR = vec4(mix(metal, face, face_cover), alpha);
}
