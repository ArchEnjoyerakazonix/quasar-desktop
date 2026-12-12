precision highp float;
varying vec2 v_texcoord;
uniform sampler2D tex;

void main() {
    vec4 pix = texture2D(tex, v_texcoord);
    vec3 color = pix.rgb;

    // 1. Deep Black Crush (Crush near-black noise below 3% to true black)
    color = max(vec3(0.0), color - vec3(0.015)) / 0.985;

    // 2. OLED S-Curve Contrast adjustment
    color = pow(color, vec3(1.12));

    // 3. Digital Vibrance / Color Saturation boost (+15%)
    float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
    color = mix(vec3(luma), color, 1.15);

    gl_FragColor = vec4(clamp(color, 0.0, 1.0), pix.a);
}
