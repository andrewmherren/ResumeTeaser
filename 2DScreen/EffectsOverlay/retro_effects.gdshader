shader_type canvas_item;

uniform float static_strength = 0.4;
uniform float banding_strength = 0.2;
uniform float glitch_strength = 0.01;
uniform float band_count = 5.0;

float rand(vec2 co){
    return fract(sin(dot(co, vec2(12.9898,78.233))) * 43758.5453);
}

void fragment() {
    vec2 uv = UV;

    // Horizontal glitch wobble
    uv.x += sin(TIME * 20.0 + uv.y * 80.0) * glitch_strength;

    // Static noise
    float noise = rand(uv * 1000.0 + TIME);

    // Banding with controllable width
    float band = step(0.5, fract((uv.y + TIME * 0.02) * band_count));

    float final = noise * static_strength + band * banding_strength;

    COLOR = vec4(vec3(final), final);
}
