shader_type canvas_item;
render_mode unshaded;
varying vec4 vertex_tint;
void vertex() { vertex_tint = COLOR; }
void fragment() {
    vec4 pixel = texture(TEXTURE, UV);
    float chroma = min(pixel.r, pixel.b) - pixel.g;
    float alpha = 1.0 - smoothstep(0.18, 0.52, chroma);
    // Remove the magenta fringe without discarding the character's dark shell.
    float fringe = smoothstep(0.08, 0.35, chroma);
    pixel.rb = mix(pixel.rb, vec2(pixel.g), fringe * (1.0 - alpha));
    COLOR = vec4(pixel.rgb, pixel.a * alpha) * vertex_tint;
}
