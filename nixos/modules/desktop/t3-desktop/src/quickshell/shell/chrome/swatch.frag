#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float fade;
    vec2 grid;
    vec4 swatch;
};

float bayer4(vec2 cell) {
    ivec2 c = ivec2(mod(cell, 4.0));
    int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
    return (float(m[c.y * 4 + c.x]) + 0.5) / 16.0;
}

void main() {
    vec2 cell = floor(qt_TexCoord0 * grid);
    vec2 p = (cell + 0.5) / grid * 2.0 - 1.0;
    float r = length(p);
    float solid = clamp((1.0 - r) / fade, 0.0, 1.0);
    fragColor = solid > bayer4(cell) ? swatch * qt_Opacity : vec4(0.0);
}
