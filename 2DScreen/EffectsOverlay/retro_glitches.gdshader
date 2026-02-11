shader_type canvas_item;

uniform bool band_active = true;
uniform float band_y = 0.5;
uniform float band_height = 0.5;
uniform float band_strength = 1;

uniform bool tear_active = true;
uniform float tear_y = 0.3;
uniform float tear_height = 0.02;
uniform float tear_offset = 0.05;

uniform bool hold_active = true;
uniform float hold_offset = 0.01;

uniform bool burst_active = true;
uniform float burst_strength = 0.5;

float rand(vec2 co){
    return fract(sin(dot(co, vec2(12.9898,78.233))) * 43758.5453);
}

void fragment() {
    vec2 uv = UV;
    vec4 out_col = vec4(0.0);

    // Band
    if (band_active) {
        float dist = abs(uv.y - band_y);
        float mask = smoothstep(band_height, 0.0, dist);
        float val = rand(uv * 1000.0 + TIME) * mask * band_strength;
        out_col += vec4(vec3(val), val);
    }

    // Horizontal tear
    if (tear_active) {
        if (abs(uv.y - tear_y) < tear_height) {
            uv.x += tear_offset; // offsets texture coords
            float val = rand(uv * 1000.0 + TIME) * 0.5;
            out_col += vec4(vec3(val), val);
        }
    }

    // Vertical hold
    if (hold_active) {
        uv.y = fract(uv.y + hold_offset);
        float val = rand(uv * 1000.0 + TIME) * 0.3;
        out_col += vec4(vec3(val), val);
    }

    // Burst line
    if (burst_active) {
        float line = step(0.99, rand(vec2(TIME, uv.y)));
        out_col += vec4(vec3(line * burst_strength), line * burst_strength);
    }

    COLOR = out_col;
}

