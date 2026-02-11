shader_type spatial;

uniform sampler2D primary_texture;
uniform sampler2D overlay_texture;
uniform float overlay_alpha : hint_range(0,1) = 1.0;

void fragment() {
    vec4 base = texture(primary_texture, UV);
    vec4 overlay = texture(overlay_texture, UV);
    vec4 final_color = mix(base, overlay, overlay.a * overlay_alpha);
    ALBEDO = final_color.rgb;
    EMISSION = final_color.rgb;
}
