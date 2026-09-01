#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

/*
 * ============================================================
 * Common bit reader
 * ============================================================
 */

typedef struct {
    const uint8_t *data;
    size_t size;
    size_t byte_pos;
    unsigned bit_pos;       // 0 = MSB, 7 = LSB
} BitReader;

static void br_init(BitReader *br, const uint8_t *data, size_t size)
{
    br->data = data;
    br->size = size;
    br->byte_pos = 0;
    br->bit_pos = 0;
}

static unsigned br_read_bit(BitReader *br)
{
    if (br->byte_pos >= br->size)
        return 0;

    unsigned bit = (br->data[br->byte_pos] >> (7 - br->bit_pos)) & 1;

    br->bit_pos++;

    if (br->bit_pos == 8) {
        br->bit_pos = 0;
        br->byte_pos++;
    }

    return bit;
}

static uint32_t br_read_bits(BitReader *br, unsigned n)
{
    uint32_t result = 0;

    for (unsigned i = 0; i < n; i++)
        result = (result << 1) | br_read_bit(br);

    return result;
}

/*
 * Faster peek/read interface.
 * The buffer contains bits starting at the current position.
 */

typedef struct {
    const uint8_t *data;
    size_t size;
    size_t byte_pos;
    uint64_t buffer;
    unsigned bits;
} FastBitReader;

static void fbr_init(FastBitReader *br, const uint8_t *data, size_t size)
{
    br->data = data;
    br->size = size;
    br->byte_pos = 0;
    br->buffer = 0;
    br->bits = 0;
}

static void fbr_refill(FastBitReader *br)
{
    while (br->bits <= 56 && br->byte_pos < br->size) {
        br->buffer = (br->buffer << 8) | br->data[br->byte_pos++];
        br->bits += 8;
    }
}

static uint32_t fbr_peek(FastBitReader *br, unsigned n)
{
    if (br->bits < n)
        fbr_refill(br);

    return (uint32_t)(br->buffer >> (br->bits - n));
}

static uint32_t fbr_read(FastBitReader *br, unsigned n)
{
    uint32_t result = fbr_peek(br, n);

    br->bits -= n;

    if (br->bits == 0)
        br->buffer = 0;
    else
        br->buffer &= ((1ULL << br->bits) - 1);

    return result;
}


/*
 * ============================================================
 * 1. Unary coding
 *
 * 00001 -> 4
 * ============================================================
 */

uint32_t decode_unary(const uint8_t *data, size_t size)
{
    BitReader br;
    br_init(&br, data, size);

    uint32_t n = 0;

    while (br_read_bit(&br) == 0)
        n++;

    return n;
}


/*
 * ============================================================
 * 2. Unary coding - optimized
 *
 * Uses CLZ-like behavior on a 32-bit word.
 * ============================================================
 */

uint32_t decode_unary_fast(uint32_t bits)
{
    /*
     * Encoding is assumed to be:
     *
     * 00001...
     *
     * Count leading zeroes.
     */
    if (bits == 0)
        return 32;

    return __builtin_clz(bits);
}


/*
 * ============================================================
 * 3. Elias gamma coding
 *
 * N = binary(N)
 * Encoding = zeros + binary(N)
 *
 * 13 = 1101 -> 0001101
 * ============================================================
 */

uint32_t decode_elias_gamma(const uint8_t *data, size_t size)
{
    BitReader br;
    br_init(&br, data, size);

    unsigned zeros = 0;

    while (br_read_bit(&br) == 0)
        zeros++;

    uint32_t value = 1;

    for (unsigned i = 0; i < zeros; i++)
        value = (value << 1) | br_read_bit(&br);

    return value;
}


/*
 * ============================================================
 * 4. Elias gamma - fast
 *
 * Peek a large word and use CLZ to find the unary prefix.
 * ============================================================
 */

uint32_t decode_elias_gamma_fast(const uint8_t *data, size_t size)
{
    FastBitReader br;
    fbr_init(&br, data, size);

    uint32_t bits = fbr_peek(&br, 32);

    unsigned zeros = __builtin_clz(bits);

    fbr_read(&br, zeros + 1);

    uint32_t suffix = fbr_read(&br, zeros);

    return (1U << zeros) | suffix;
}


/*
 * ============================================================
 * 5. Elias delta coding
 *
 * First encode gamma(bit-length(N)),
 * then N without its leading 1.
 * ============================================================
 */

uint32_t decode_elias_delta(const uint8_t *data, size_t size)
{
    BitReader br;
    br_init(&br, data, size);

    unsigned zeros = 0;

    while (br_read_bit(&br) == 0)
        zeros++;

    unsigned length = 1;

    for (unsigned i = 0; i < zeros; i++)
        length = (length << 1) | br_read_bit(&br);

    uint32_t value = 1;

    for (unsigned i = 1; i < length; i++)
        value = (value << 1) | br_read_bit(&br);

    return value;
}


/*
 * ============================================================
 * 6. Rice coding
 *
 * value = quotient * 2^k + remainder
 *
 * quotient = unary
 * remainder = k bits
 * ============================================================
 */

uint32_t decode_rice(const uint8_t *data, size_t size, unsigned k)
{
    BitReader br;
    br_init(&br, data, size);

    uint32_t quotient = 0;

    while (br_read_bit(&br) == 1)
        quotient++;

    uint32_t remainder = br_read_bits(&br, k);

    return (quotient << k) | remainder;
}


/*
 * ============================================================
 * 7. Rice coding - optimized
 *
 * Use CLZ/CTZ-like operation to find unary termination.
 * ============================================================
 */

uint32_t decode_rice_fast(uint32_t bits, unsigned k)
{
    /*
     * Assumes unary portion is:
     *
     * 11110
     *
     * followed by k-bit remainder.
     */

    uint32_t inverted = ~bits;

    unsigned quotient = __builtin_clz(inverted);

    uint32_t remainder =
        (bits >> (32 - quotient - 1 - k)) &
        ((1U << k) - 1);

    return (quotient << k) | remainder;
}


/*
 * ============================================================
 * 8. Golomb coding
 *
 * Generalization of Rice coding.
 *
 * q = unary quotient
 * r = remainder
 *
 * Uses truncated binary for the remainder.
 * ============================================================
 */

uint32_t decode_golomb(const uint8_t *data, size_t size, unsigned m)
{
    BitReader br;
    br_init(&br, data, size);

    unsigned q = 0;

    while (br_read_bit(&br))
        q++;

    unsigned b = 0;
    while ((1U << b) < m)
        b++;

    unsigned threshold = (1U << b) - m;

    uint32_t r;

    if (threshold == 0) {
        r = br_read_bits(&br, b);
    } else {
        r = br_read_bits(&br, b - 1);

        if (r >= threshold) {
            r = (r << 1) | br_read_bit(&br);
            r -= threshold;
        }
    }

    return q * m + r;
}


/*
 * ============================================================
 * 9. ULEB128
 *
 * Seven payload bits per byte.
 * MSB = continuation bit.
 * ============================================================
 */

uint64_t decode_uleb128(const uint8_t *data, size_t size)
{
    uint64_t result = 0;
    unsigned shift = 0;

    for (size_t i = 0; i < size; i++) {
        uint8_t byte = data[i];

        result |= ((uint64_t)(byte & 0x7F)) << shift;

        if (!(byte & 0x80))
            break;

        shift += 7;
    }

    return result;
}


/*
 * ============================================================
 * 10. SLEB128
 *
 * Signed version of LEB128.
 * ============================================================
 */

int64_t decode_sleb128(const uint8_t *data, size_t size)
{
    int64_t result = 0;
    unsigned shift = 0;

    for (size_t i = 0; i < size; i++) {
        uint8_t byte = data[i];

        result |= ((int64_t)(byte & 0x7F)) << shift;
        shift += 7;

        if (!(byte & 0x80)) {
            if (shift < 64 && (byte & 0x40))
                result |= -(1LL << shift);

            break;
        }
    }

    return result;
}


/*
 * ============================================================
 * 11. Zigzag decoding
 *
 * Encoded:
 *
 * 0 ->  0
 * 1 -> -1
 * 2 ->  1
 * 3 -> -2
 * 4 ->  2
 * ============================================================
 */

int32_t decode_zigzag(uint32_t value)
{
    return (int32_t)((value >> 1) ^ -(value & 1));
}


/*
 * ============================================================
 * 12. Zigzag + ULEB128
 *
 * Common combination in protobuf-style formats.
 * ============================================================
 */

int64_t decode_zigzag_uleb128(const uint8_t *data, size_t size)
{
    uint64_t value = decode_uleb128(data, size);

    return (int64_t)((value >> 1) ^ -(value & 1));
}


/*
 * ============================================================
 * 13. Run-Length Encoding
 *
 * Example:
 *
 * AAAAAABBCC -> (A,6), (B,2), (C,2)
 *
 * Input format here:
 * [count][value][count][value]...
 * ============================================================
 */

size_t decode_rle(const uint8_t *data,
                  size_t size,
                  uint8_t *output,
                  size_t output_size)
{
    size_t in = 0;
    size_t out = 0;

    while (in + 1 < size && out < output_size) {
        uint8_t count = data[in++];
        uint8_t value = data[in++];

        for (unsigned i = 0;
             i < count && out < output_size;
             i++)
            output[out++] = value;
    }

    return out;
}


/*
 * ============================================================
 * 14. Delta decoding
 *
 * Encoded:
 *
 * 10, 2, 3, -1
 *
 * Decoded:
 *
 * 10, 12, 15, 14
 * ============================================================
 */

void decode_delta(const int32_t *input,
                  int32_t *output,
                  size_t count)
{
    if (count == 0)
        return;

    output[0] = input[0];

    for (size_t i = 1; i < count; i++)
        output[i] = output[i - 1] + input[i];
}


/*
 * ============================================================
 * 15. Fixed-width bit packing
 *
 * N values packed consecutively using 'width' bits.
 * ============================================================
 */

void decode_bitpacked(const uint8_t *data,
                      size_t size,
                      unsigned width,
                      uint32_t *output,
                      size_t count)
{
    BitReader br;
    br_init(&br, data, size);

    for (size_t i = 0; i < count; i++)
        output[i] = br_read_bits(&br, width);
}


/*
 * ============================================================
 * 16. Fixed-width bit packing - fast
 *
 * Same encoding, but uses a large buffered bit reader.
 * ============================================================
 */

void decode_bitpacked_fast(const uint8_t *data,
                           size_t size,
                           unsigned width,
                           uint32_t *output,
                           size_t count)
{
    FastBitReader br;
    fbr_init(&br, data, size);

    for (size_t i = 0; i < count; i++)
        output[i] = fbr_read(&br, width);
}


/*
 * ============================================================
 * 17. Fibonacci coding
 *
 * Fibonacci representation uses:
 *
 * 1, 2, 3, 5, 8, ...
 *
 * Encoding ends with "11".
 *
 * Example conceptually:
 *
 * coefficients * Fibonacci numbers
 * ============================================================
 */

uint32_t decode_fibonacci(const uint8_t *data, size_t size)
{
    BitReader br;
    br_init(&br, data, size);

    uint32_t f1 = 1;
    uint32_t f2 = 2;
    uint32_t value = 0;

    unsigned previous = 0;

    while (1) {
        unsigned bit = br_read_bit(&br);

        if (bit && previous) {
            /*
             * Second consecutive 1 is the terminator.
             */
            break;
        }

        if (bit)
            value += f1;

        previous = bit;

        uint32_t next = f1 + f2;
        f1 = f2;
        f2 = next;
    }

    return value;
}


/*
 * ============================================================
 * 18. Exp-Golomb coding
 *
 * Used heavily in H.264/H.265.
 *
 * ue(v):
 *
 * count leading zeros
 * read suffix
 * code_num = 2^zeros - 1 + suffix
 * ============================================================
 */

uint32_t decode_exp_golomb(const uint8_t *data, size_t size)
{
    BitReader br;
    br_init(&br, data, size);

    unsigned zeros = 0;

    while (br_read_bit(&br) == 0)
        zeros++;

    uint32_t suffix = br_read_bits(&br, zeros);

    return ((1U << zeros) - 1) + suffix;
}


/*
 * ============================================================
 * 19. Huffman decoding - tree traversal
 *
 * This represents the memory-efficient approach.
 *
 * Every bit traverses one tree edge.
 * ============================================================
 */

typedef struct HuffmanNode {
    int child[2];
    int symbol;
} HuffmanNode;

int decode_huffman_tree(const uint8_t *data,
                        size_t size,
                        HuffmanNode *tree)
{
    BitReader br;
    br_init(&br, data, size);

    int node = 0;

    while (tree[node].symbol < 0) {
        unsigned bit = br_read_bit(&br);
        node = tree[node].child[bit];

        if (node < 0)
            return -1;
    }

    return tree[node].symbol;
}


/*
 * ============================================================
 * 20. Huffman decoding - lookup table
 *
 * This represents the time-efficient approach.
 *
 * Instead of walking one node per bit:
 *
 *     bits -> table lookup -> symbol + length
 *
 * This uses more memory but can decode substantially faster.
 * ============================================================
 */

typedef struct {
    uint16_t symbol;
    uint8_t length;
} HuffmanEntry;

int decode_huffman_table(const uint8_t *data,
                         size_t size,
                         HuffmanEntry *table,
                         unsigned table_bits)
{
    FastBitReader br;
    fbr_init(&br, data, size);

    uint32_t bits = fbr_peek(&br, table_bits);

    HuffmanEntry entry = table[bits];

    if (entry.length == 0)
        return -1;

    fbr_read(&br, entry.length);

    return entry.symbol;
}


/*
 * ============================================================
 * Example main
 * ============================================================
 */

int main(void)
{
    /*
     * --------------------------------------------------------
     * Unary
     *
     * 00001 = 4
     * --------------------------------------------------------
     */

    uint8_t unary[] = {0x10};   // 00010000

    printf("Unary: %u\n",
           decode_unary(unary, sizeof(unary)));


    /*
     * --------------------------------------------------------
     * Elias gamma
     *
     * 13 = 1101
     * encoded = 0001101
     *
     * Stored MSB first:
     * 00011010
     * --------------------------------------------------------
     */

    uint8_t gamma[] = {0x1A};

    printf("Elias gamma: %u\n",
           decode_elias_gamma(gamma, sizeof(gamma)));


    /*
     * --------------------------------------------------------
     * ULEB128
     *
     * 624485 -> E5 8E 26
     * --------------------------------------------------------
     */

    uint8_t uleb[] = {0xE5, 0x8E, 0x26};

    printf("ULEB128: %llu\n",
           (unsigned long long)
           decode_uleb128(uleb, sizeof(uleb)));


    /*
     * --------------------------------------------------------
     * Zigzag
     * --------------------------------------------------------
     */

    printf("Zigzag 1: %d\n",
           decode_zigzag(1));

    printf("Zigzag 2: %d\n",
           decode_zigzag(2));

    printf("Zigzag 3: %d\n",
           decode_zigzag(3));


    /*
     * --------------------------------------------------------
     * RLE
     *
     * 4xA, 3xB, 2xC
     * --------------------------------------------------------
     */

    uint8_t rle[] = {
        4, 'A',
        3, 'B',
        2, 'C'
    };

    uint8_t output[32];

    size_t decoded =
        decode_rle(rle, sizeof(rle),
                   output, sizeof(output));

    printf("RLE: ");

    for (size_t i = 0; i < decoded; i++)
        putchar(output[i]);

    putchar('\n');


    /*
     * --------------------------------------------------------
     * Delta
     * --------------------------------------------------------
     */

    int32_t deltas[] = {
        10, 2, 3, -1, 5
    };

    int32_t values[5];

    decode_delta(deltas, values, 5);

    printf("Delta:");

    for (int i = 0; i < 5; i++)
        printf(" %d", values[i]);

    putchar('\n');


    /*
     * --------------------------------------------------------
     * Exp-Golomb
     *
     * Example bitstream:
     *
     * 00101 -> code_num = 4
     * --------------------------------------------------------
     */

    uint8_t exp_golomb[] = {0x28};

    printf("Exp-Golomb: %u\n",
           decode_exp_golomb(exp_golomb,
                             sizeof(exp_golomb)));


    return 0;
}