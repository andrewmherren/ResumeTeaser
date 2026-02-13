shader_type canvas_item;

uniform float blur_strength = 1.0;
uniform float bw_amount = 1.0;
uniform float fade = 0.0;  // 0.0 = fully visible, 1.0 = fully black

uniform float v_drift_strength = 2.5;
uniform float h_drift_strength = 1.5;
uniform float drift_speed = 1.5;

void fragment() {
    float t = TIME * drift_speed;

    vec2 drift = vec2(
        sin(t * 1.3) * h_drift_strength,
        sin(t * 1.7) * v_drift_strength
    );

    vec2 uv = UV + drift * TEXTURE_PIXEL_SIZE;

    vec2 size = vec2(textureSize(TEXTURE, 0));
    vec2 px = blur_strength / size;

    vec4 col = vec4(0.0);

    col += texture(TEXTURE, uv + vec2(-px.x, -px.y));
    col += texture(TEXTURE, uv + vec2( 0.0,  -px.y));
    col += texture(TEXTURE, uv + vec2( px.x, -px.y));
    col += texture(TEXTURE, uv + vec2(-px.x,  0.0));
    col += texture(TEXTURE, uv);
    col += texture(TEXTURE, uv + vec2( px.x,  0.0));
    col += texture(TEXTURE, uv + vec2(-px.x,  px.y));
    col += texture(TEXTURE, uv + vec2( 0.0,   px.y));
    col += texture(TEXTURE, uv + vec2( px.x,  px.y));

    col /= 9.0;

    float luma = dot(col.rgb, vec3(0.2126, 0.7152, 0.0722));
    col.rgb = mix(col.rgb, vec3(luma), bw_amount);
    
    // Apply fade to black
    col.rgb = mix(col.rgb, vec3(0.0), fade);

    COLOR = col;
}
