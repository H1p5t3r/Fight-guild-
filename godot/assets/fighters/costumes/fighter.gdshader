shader_type canvas_item;
#include "res://assets/fighters/costumes/colors.gdshaderinc"

// Swing trails carry the paint in their vertices instead of a texture.
uniform bool vertex_paint = false;
uniform bool win_print = false;
uniform sampler2D win_masks : filter_linear, repeat_disable;
varying vec4 modulation;

void vertex() {
	modulation = COLOR;
}

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	vec4 paper = vertex_paint ? pixel * modulation : pixel;
	vec4 painted = costume_color(paper);
	if (win_print) {
		vec2 mask_uv = vec2((float(alternate_fighter) + UV.x) / 6.0, UV.y);
		painted = mix(paper, painted, texture(win_masks, mask_uv).r);
	}
	COLOR = vertex_paint ? painted : painted * modulation;
}
