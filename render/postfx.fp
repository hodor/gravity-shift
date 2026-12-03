#version 140

// Draws the world image over the screen. fx.x, from 0 to 1, is how strong
// the slow motion look is: the image blurs, loses colour, turns cool and
// darkens toward its edges. fx.yz is the size of one pixel in uv units.
in mediump vec2 var_uv;

out vec4 out_fragColor;

uniform mediump sampler2D tex0;

uniform fs_uniforms
{
    mediump vec4 fx;
};

void main()
{
    float k = fx.x;
    vec3 color = texture(tex0, var_uv).rgb;
    if (k > 0.0)
    {
        // A disc of samples in three rings, wider rings weighted less.
        vec3 sum = color;
        float total = 1.0;
        float radius = 10.0 * k;
        for (int ring = 1; ring <= 3; ring++)
        {
            float r = radius * float(ring) / 3.0;
            float w = 1.0 - float(ring) * 0.2;
            for (int i = 0; i < 10; i++)
            {
                float a = 6.2831853 * (float(i) + 0.5 * float(ring)) / 10.0;
                vec2 off = vec2(cos(a), sin(a)) * r * fx.yz;
                sum += texture(tex0, var_uv + off).rgb * w;
                total += w;
            }
        }
        vec3 blurred = sum / total;
        float grey = dot(blurred, vec3(0.299, 0.587, 0.114));
        vec3 cool = mix(blurred, vec3(grey) * vec3(0.75, 0.9, 1.15), 0.7 * k);
        vec2 d = var_uv - 0.5;
        float vignette = 1.0 - k * smoothstep(0.2, 0.75, length(d * vec2(1.3, 1.0)));
        color = cool * vignette;
    }
    out_fragColor = vec4(color, 1.0);
}
