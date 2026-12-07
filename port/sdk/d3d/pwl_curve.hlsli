// Xenos RGB gamma conversion shared by compute resolves and attachment loads.
float pwl_to_linear(float gamma)
{
    gamma = saturate(gamma);
    float scale, offset;
    if (gamma >= 96.0 / 255.0) {
        if (gamma >= 192.0 / 255.0) { scale = 8.0 / 1024.0; offset = -1024.0; }
        else                        { scale = 4.0 / 1024.0; offset = -256.0; }
    } else {
        if (gamma >= 64.0 / 255.0)  { scale = 2.0 / 1024.0; offset = -64.0; }
        else                        { scale = 1.0 / 1024.0; offset = 0.0; }
    }
    float value = gamma * ((255.0 * 1024.0) * scale) + offset;
    value += trunc(value * scale);
    return value * (1.0 / 1023.0);
}

float linear_to_pwl(float value)
{
    value = saturate(value);
    float scale, offset;
    if (value >= 128.0 / 1023.0) {
        if (value >= 512.0 / 1023.0) { scale = 1023.0 / 8.0; offset = 128.0 / 255.0; }
        else                          { scale = 1023.0 / 4.0; offset = 64.0 / 255.0; }
    } else {
        if (value >= 64.0 / 1023.0)  { scale = 1023.0 / 2.0; offset = 32.0 / 255.0; }
        else                          { scale = 1023.0; offset = 0.0; }
    }
    return trunc(value * scale + 1.0 / 64.0) * (1.0 / 255.0) + offset;
}
