#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    float aspect;
    int pattern;
};
layout(binding = 1) uniform sampler2D source;

void main()
{
    vec2 uv = qt_TexCoord0;
    float distanceField = uv.x;
    float radius = length((uv - vec2(0.5)) * vec2(aspect, 1.0))
        / length(vec2(aspect * 0.5, 0.5));

    // The quickPaper theme script selects a random awww transition.
    // Recreate the circular, wipe and wave families in Plasma's image layer.
    if (pattern == 1)
        distanceField = 1.0 - uv.x;
    else if (pattern == 2)
        distanceField = radius;
    else if (pattern == 3)
        distanceField = 1.0 - radius;
    else if (pattern == 4)
        distanceField = (uv.y + 0.07 * sin(uv.x * 12.0 + progress * 5.0) + 0.07) / 1.14;
    else if (pattern == 5)
        distanceField = (uv.x + uv.y) * 0.5;

    float boundary = mix(-0.025, 1.025, clamp(progress, 0.0, 1.0));
    float covered = 1.0 - smoothstep(boundary - 0.012, boundary + 0.012, distanceField);
    fragColor = texture(source, uv) * covered * qt_Opacity;
}
