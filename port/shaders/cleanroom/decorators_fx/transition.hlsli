static const float fxTau = 6.28318530718;

float transition_shape(int mode, float x)
{
    if (mode == 0) return x;
    if (mode == 1) return sqrt(x);
    if (mode == 2) return sqrt(sqrt(x));
    float square = x * x;
    if (mode == 3) return square;
    if (mode == 4) return square * square;
    if (mode == 5) return cos(fxTau * (x + 1));
    return mode == 6 ? 1 : 0;
}
