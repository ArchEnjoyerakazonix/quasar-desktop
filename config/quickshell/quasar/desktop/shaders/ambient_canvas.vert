#version 440

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 qt_TexCoord0;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float u_time;
    vec2 u_resolution;
    float u_rain;
    float u_thunder;
    float u_fire;
    float u_wind;
    float u_forest;
    float u_lofi;
    float u_waves;
    float u_alpha;
    float u_snow;
    float u_blizzard;
    float u_pad1;
    float u_pad2;
} ubuf;

void main() {
    qt_TexCoord0 = qt_MultiTexCoord0;
    gl_Position = ubuf.qt_Matrix * qt_Vertex;
}
