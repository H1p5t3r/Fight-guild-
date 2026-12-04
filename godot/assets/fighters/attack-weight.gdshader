shader_type canvas_item;
#include "res://assets/fighters/costumes/colors.gdshaderinc"
uniform vec4 atlas_bounds;
uniform float units;
uniform vec3 body_shift;
uniform vec2 strike_tip;
uniform float tip_pin;
uniform bool bridge_enabled;
uniform sampler2D bridge_art : source_color, filter_linear, repeat_disable;
uniform vec4 bridge_uv;
uniform vec4 bridge_world;
varying vec2 paper;
varying vec2 paper_uv;
varying vec4 tint;

void vertex(){
	vec2 side = sign(UV - (atlas_bounds.xy + atlas_bounds.zw) * 0.5);
	if (bridge_enabled) {
		VERTEX=(bridge_world.xy+(side*0.5+0.5)*bridge_world.zw)/units;
	}
	vec2 border = side * (18.0 + 16.0 * float(bridge_enabled)) / units;
	VERTEX += border;
	paper = VERTEX * units;
	paper_uv = UV + border * TEXTURE_PIXEL_SIZE;
	tint = COLOR;
}

vec2 displacement(vec2 p){
	float pelvis = smoothstep(0.0, 51.0, -p.y);
	float chest = smoothstep(33.0, 100.0, -p.y);
	// Preserve skull and chest volume. Ankles stay planted as hips lead the chest.
	float free_motion = 1.0 - tip_pin * (1.0 - smoothstep(5.0, 38.0, distance(p,strike_tip)));
	vec2 shift = free_motion * vec2(body_shift.x * pelvis + body_shift.y * chest, body_shift.z * pelvis);
	return bridge_enabled ? vec2(0.0) : shift;
}

void fragment(){
	vec2 source = paper - displacement(paper);
	source = paper - displacement(source);
	vec2 uv = paper_uv + (source - paper) / units * TEXTURE_PIXEL_SIZE;
	vec2 safe_uv = clamp(uv, atlas_bounds.xy + 0.5 * TEXTURE_PIXEL_SIZE, atlas_bounds.zw - 0.5 * TEXTURE_PIXEL_SIZE);
	float inside = float(all(greaterThanEqual(uv,atlas_bounds.xy)) && all(lessThan(uv,atlas_bounds.zw)));
	if (bridge_enabled) {
		vec2 paper_point=(source-bridge_world.xy)/bridge_world.zw;
		vec2 texel=.5/vec2(textureSize(bridge_art,0));
		vec2 art_uv=clamp(mix(bridge_uv.xy,bridge_uv.zw,paper_point),bridge_uv.xy+texel,bridge_uv.zw-texel);
		float covered=float(all(greaterThanEqual(paper_point,vec2(0.0))) && all(lessThan(paper_point,vec2(1.0))));
		COLOR=costume_color(texture(bridge_art,art_uv))*tint*covered;
	} else {
		COLOR = costume_color(texture(TEXTURE, safe_uv)) * tint * inside;
	}
}
