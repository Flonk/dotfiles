#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float yaw;
    float pitch;
    float zoom;
    float levels;
    vec2 grid;
};

vec3 labToLinear(vec3 lab) {
    float l = pow(lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z, 3.0);
    float m = pow(lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z, 3.0);
    float s = pow(lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z, 3.0);
    return vec3(
        4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
        -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
        -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s);
}

vec3 encode(vec3 c) {
    c = clamp(c, 0.0, 1.0);
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

vec3 toLab(vec3 v) {
    float cy = cos(yaw), sy = sin(yaw), cp = cos(pitch), sp = sin(pitch);
    vec3 u = vec3(v.x, cp * v.y + sp * v.z, -sp * v.y + cp * v.z);
    vec3 w = vec3(cy * u.x - sy * u.z, u.y, sy * u.x + cy * u.z);
    return vec3(w.y + 0.5, w.x, w.z);
}

bool inside(vec3 v) {
    vec3 lab = toLab(v);
    if (lab.x <= 0.0 || lab.x >= 1.0)
        return false;
    vec3 c = labToLinear(lab);
    return all(greaterThanEqual(c, vec3(0.0))) && all(lessThanEqual(c, vec3(1.0)));
}

float bayer4(vec2 cell) {
    ivec2 c = ivec2(mod(cell, 4.0));
    int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
    return (float(m[c.y * 4 + c.x]) + 0.5) / 16.0;
}

void main() {
    vec2 cell = floor(qt_TexCoord0 * grid);
    vec2 uv = ((cell + 0.5) / grid) * 2.0 - 1.0;
    vec2 xy = vec2(uv.x, -uv.y) * zoom;

    const int steps = 120;
    float near = 0.7;
    float far_ = -0.7;
    float dz = (near - far_) / float(steps);
    float z = near;
    bool hit = false;
    for (int i = 0; i < steps; i++) {
        if (inside(vec3(xy, z))) {
            hit = true;
            break;
        }
        z -= dz;
    }
    if (!hit) {
        fragColor = vec4(0.0);
        return;
    }
    float lo = z, hi = z + dz;
    for (int i = 0; i < 8; i++) {
        float mid = 0.5 * (lo + hi);
        if (inside(vec3(xy, mid)))
            lo = mid;
        else
            hi = mid;
    }
    vec3 colour = encode(labToLinear(toLab(vec3(xy, lo))));
    float t = bayer4(cell);
    vec3 q = floor(colour * (levels - 1.0) + t) / (levels - 1.0);
    fragColor = vec4(q, 1.0) * qt_Opacity;
}
