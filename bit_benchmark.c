volatile int result;

static int bit_work(int x)
{
    int r = 0;

    for (int i = 0; i < 1000000; ++i) {
        r += __builtin_popcount(x);
        r += __builtin_ctz(x | 1);
        r += __builtin_clz(x | 1);

        x ^= r;
        x = (x << 7) | (x >> 25);
        x &= ~(x >> 3);
    }

    return r ^ x;
}

int main(void)
{
    result = bit_work(0x12345678);
    return 0;
}