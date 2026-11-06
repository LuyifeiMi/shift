shader_type canvas_item;
render_mode unshaded;
uniform float autumn = 0.0;
uniform float winter = 0.0;
uniform float alive = 0.0;
uniform bool edge_feather = false;
varying vec4 vertex_tint;
void vertex() { vertex_tint = COLOR; }
void fragment() {
    vec4 p = texture(TEXTURE, UV);
    float lum = dot(p.rgb, vec3(0.24, 0.58, 0.18));
    vec3 copper = mix(vec3(0.16, 0.15, 0.115), vec3(0.92, 0.71, 0.43), smoothstep(0.0, 0.92, lum));
    p.rgb = mix(p.rgb, copper, autumn * 0.80);
    vec3 ice = vec3(lum * 0.57, lum * 0.80, lum * 0.98);
    p.rgb = mix(p.rgb, ice, winter * 0.65 * (1.0 - alive));
    if (edge_feather) {
        p.a *= smoothstep(0.0, 0.025, UV.x) * (1.0 - smoothstep(0.735, 0.801, UV.x));
    }
    COLOR = p * vertex_tint;
}
