unsigned bapp_test(unsigned a, volatile unsigned b)
{
    return (a << 1) | (b >> 31);
}