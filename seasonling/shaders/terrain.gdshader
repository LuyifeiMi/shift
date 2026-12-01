shader_type canvas_item;
render_mode unshaded;
// Paints rock from a terrain tile made by tools/build_terrain.py:
// R = distance to open air, G = distance to open air straight above (both px * 4 / 255).
uniform sampler2D stone : repeat_enable, filter_linear_mipmap;
uniform vec4 rock : source_color = vec4(0.54, 0.6, 0.46, 1.0);
uniform vec4 deep : source_color = vec4(0.17, 0.23, 0.2, 1.0);
uniform vec4 rim : source_color = vec4(0.12, 0.16, 0.14, 1.0);
uniform vec4 cap : source_color = vec4(0.6, 0.74, 0.47, 1.0);
uniform vec4 cap_shade : source_color = vec4(0.36, 0.5, 0.33, 1.0);
uniform float cap_depth = 8.0;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 m = texture(TEXTURE, UV);
	float d = m.r * 63.75;
	float up = m.g * 63.75;
	float alpha = smoothstep(0.35, 1.25, d);
	if (alpha <= 0.0) {
		discard;
	}
	vec3 tex = texture(stone, world / 340.0).rgb;
	float lum = dot(tex, vec3(0.3, 0.59, 0.11));
	// Large-scale variation so big rock masses are not one flat colour.
	float broad = texture(stone, world / 1400.0 + vec2(0.37, 0.11)).r;
	vec3 col = rock.rgb * (0.6 + lum * 0.8);
	// Rock darkens away from the open air so caves read as deep and the edges as lit,
	// but keeps its stone texture all the way in.
	vec3 inner = deep.rgb * (0.62 + lum * 0.95) * (0.88 + broad * 0.3);
	col = mix(col, inner, smoothstep(3.0, 30.0, d));
	// Thin dark outline along every edge.
	col = mix(rim.rgb, col, smoothstep(1.0, 2.6, d));
	// Moss, grass, fallen leaves or snow on top surfaces only.
	float n = texture(stone, world / 70.0).g;
	float th = cap_depth * (0.65 + n * 0.7);
	float c = (1.0 - smoothstep(th - 1.2, th, up)) * smoothstep(0.0, 1.0, up);
	vec3 top = mix(cap_shade.rgb, cap.rgb, 1.0 - smoothstep(0.0, th, up) * 0.6);
	col = mix(col, top * (0.88 + lum * 0.24), c);
	COLOR = vec4(col, alpha);
}
