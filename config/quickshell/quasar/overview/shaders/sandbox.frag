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
    vec2 st = v_uv * 2.0 - 1.0;
    float size = 0.98;
    
    vec2 absSt = abs(st);
    float d = max(absSt.x, absSt.y);
    
    // Расстояние от края квадрата
    float edgeDist = abs(d - size);
    
    // Толщина линии (увеличена, чтобы не проваливаться в пиксельную сетку)
    float lineWidth = mix(0.02, 0.035, ubuf.u_activeState);
    
    // Очень мягкое сглаживание для полного исключения "точек"
    float solidLine = 1.0 - smoothstep(lineWidth - 0.015, lineWidth + 0.015, edgeDist);
    
    // Наружное свечение (Bloom) 
    // Заметно слабее для неактивных рамок (0.15) и очень сильное для активной (1.2)
    float lineBloom = exp(-edgeDist * mix(10.0, 12.0, ubuf.u_activeState)) * mix(0.15, 1.2, ubuf.u_activeState);

    // Внутренняя заливка (убрана у неактивных)
    float innerFill = (d < size) ? mix(0.0, 0.15, ubuf.u_activeState) : 0.0;
    
    float alpha = solidLine + lineBloom + innerFill;
    alpha = clamp(alpha, 0.0, 1.0);
    
    // Базовая прозрачность всей карточки (неактивные повышены до 0.35)
    float baseOpacity = mix(0.35, 1.0, ubuf.u_activeState);
    
    fragColor = vec4(ubuf.u_color.rgb * alpha, alpha) * ubuf.qt_Opacity * baseOpacity;
}
