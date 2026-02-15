shader_type spatial;

uniform sampler2D primary_texture;
uniform sampler2D overlay_texture;
uniform float overlay_alpha : hint_range(0,1) = 1.0;
uniform float power : hint_range(0,1) = 1.0;

void fragment() {
    float p = clamp(power, 0.0, 1.0);
    float ease = smoothstep(0.0, 1.0, p);

    vec2 uv = UV;

    // --- Geometry collapse (real CRT behavior)
    float collapse = mix(0.001, 1.0, ease);
    uv.y = (uv.y - 0.5) * collapse + 0.5;

    // --- Visibility band (hard mask)
    float visible_band = 
        smoothstep(0.5 - collapse*0.5, 0.5, UV.y) *
        (1.0 - smoothstep(0.5, 0.5 + collapse*0.5, UV.y));

    // --- Base energy concentration
    float energy = 1.0 / collapse;
    energy = clamp(energy, 1.0, 4.0);

    // ================= FLASH SPIKE =================
    // Tune these three numbers and you're done forever
    float flash_center   = 0.15;  // where the flash peaks
    float flash_width    = 0.03;  // how wide it is
    float flash_strength = 60.0;  // how nuclear it is

    // Gaussian flash curve
    float flash = exp(-pow((p - flash_center) / flash_width, 2.0));
    flash *= flash_strength;
    // ===============================================

    energy += flash;

    vec4 base = texture(primary_texture, uv);
    vec4 overlay = texture(overlay_texture, uv);
    vec4 final_color = mix(base, overlay, overlay.a * overlay_alpha);

    final_color.rgb *= visible_band * ease;
    final_color.rgb *= energy;

    ALBEDO = final_color.rgb;
    EMISSION = final_color.rgb;
}
