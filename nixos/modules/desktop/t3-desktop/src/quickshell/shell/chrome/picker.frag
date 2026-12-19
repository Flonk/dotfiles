#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float lightness;
    float chroma;
    float hue;
    float axis;
    float maxChroma;
};

vec3 oklchToLinear(float L, float C, float H) {
    float h = radians(H);
    float a = C * cos(h);
    float b = C * sin(h);
    float l = pow(L + 0.3963377774 * a + 0.2158037573 * b, 3.0);
    float m = pow(L - 0.1055613458 * a - 0.0638541728 * b, 3.0);
    float s = pow(L - 0.0894841775 * a - 1.2914855480 * b, 3.0);
    return vec3(
        4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
        -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
        -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s);
}

vec3 encode(vec3 c) {
    c = clamp(c, 0.0, 1.0);
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

void main() {
    float t = qt_TexCoord0.x;
    float L = axis < 0.5 ? t : lightness;
    float C = axis > 0.5 && axis < 1.5 ? t * maxChroma : chroma;
    float H = axis > 1.5 ? t * 360.0 : hue;
    vec3 lin = oklchToLinear(L, C, H);
    bool ok = all(greaterThanEqual(lin, vec3(-0.0005))) && all(lessThanEqual(lin, vec3(1.0005)));
    if (axis > 0.5 && axis < 1.5) {
        fragColor = ok ? vec4(encode(lin), 1.0) * qt_Opacity : vec4(0.0, 0.0, 0.0, qt_Opacity);
        return;
    }
    for (int i = 0; i < 24 && !ok; i++) {
        C *= 0.85;
        lin = oklchToLinear(L, C, H);
        ok = all(greaterThanEqual(lin, vec3(-0.0005))) && all(lessThanEqual(lin, vec3(1.0005)));
    }
    fragColor = vec4(encode(lin), 1.0) * qt_Opacity;
}
