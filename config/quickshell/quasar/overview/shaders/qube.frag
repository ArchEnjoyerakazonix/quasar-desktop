#version 440
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float u_activeState;
    vec4 u_color;
} ubuf;

void main() {
    vec2 dUV = min(v_uv, 1.0 - v_uv);
    vec2 uvPerPixel = fwidth(v_uv);
    vec2 dPixel = dUV / max(uvPerPixel, vec2(0.0001));
    float minDistPx = min(dPixel.x, dPixel.y);
    
    float thickness = 1.0 + (ubuf.u_activeState * 1.5);
    float lineAlpha = 1.0 - smoothstep(thickness - 0.5, thickness + 0.5, minDistPx);
    
    float bloomAlpha = exp(-minDistPx * 0.15) * ubuf.u_activeState * 0.5;
    float innerGlow = exp(-minDistPx * 0.05) * ubuf.u_activeState * 0.2;
    
    float highlight = 1.0;
    if (dPixel.x < dPixel.y) {
        highlight = v_uv.x < 0.5 ? 1.0 : 0.3;
    } else {
        highlight = v_uv.y < 0.5 ? 1.0 : 0.3;
    }
    
    float totalAlpha = max(lineAlpha, max(bloomAlpha, innerGlow));
    vec3 finalRgb = ubuf.u_color.rgb * highlight;
    
    fragColor = vec4(finalRgb * totalAlpha, totalAlpha) * ubuf.qt_Opacity;
}
