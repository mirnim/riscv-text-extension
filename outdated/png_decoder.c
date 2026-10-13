#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <stdbool.h>
#include <string.h>

typedef uint8_t byte;

static const byte PNG_FILE_SIGNATURE[8] = {137, 80, 78, 71, 13, 10, 26, 10};
static const int CODE_LENGTH_ORDER[19] = {16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15};

typedef struct {
    uint32_t length;
    uint32_t chunk_type;
    byte* data;
    uint32_t crc;
} chunk;

bool check_png_signature(const byte* buffer){
    for (int i = 0; i < 8; i++) {
        if (buffer[i] != PNG_FILE_SIGNATURE[i]) {
            return false;
        }
    }
    return true;
}

uint32_t read_big_endian(const byte* p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | p[3];
}

chunk read_chunk(const byte* buffer, size_t offset){
    chunk c;
    c.length = read_big_endian(buffer + offset);
    c.chunk_type = read_big_endian(buffer + offset + 4);
    c.data = (byte *)(buffer + offset + 8);
    c.crc = read_big_endian(buffer + offset + 8 + c.length);
    return c;
}

typedef struct {
    uint32_t width;
    uint32_t height;
    byte bit_depth;
    byte color_type;
    byte compression_method;
    byte filter_method;
    byte interlace_method;
} IHDR;

IHDR read_IHDR(chunk c) {
    IHDR ihdr;
    ihdr.width = read_big_endian(c.data);
    ihdr.height = read_big_endian(c.data + 4);
    ihdr.bit_depth = c.data[8];
    ihdr.color_type = c.data[9];
    ihdr.compression_method = c.data[10];
    ihdr.filter_method = c.data[11];
    ihdr.interlace_method = c.data[12];

    return ihdr;
}

void read_IDAT(chunk c, byte* compressed_data, size_t compressed_offset) {
    memcpy(compressed_data + compressed_offset, c.data, c.length);
}

void parse_zlib_header(byte** compressed_data){
    printf("ZLIB HEADER: %02X %02X\n", (*compressed_data)[0], (*compressed_data)[1]);
    if ((*compressed_data)[0] != 0x78) {
        printf("Unsupported ZLIB header. Only 0x78 is supported.\n");
        return;
    }
    *compressed_data += 2;
}

typedef struct {
    const byte* buffer;
    size_t size;
    size_t byte_pos;
    int bit_pos;
} BitReader;

void bit_reader_init(BitReader* reader, const byte* buffer, size_t size) {
    reader->buffer = buffer;
    reader->size = size;
    reader->byte_pos = 0;
    reader->bit_pos = 0;
}

int bit_reader_read_bit(BitReader* reader) {
    if (reader->byte_pos >= reader->size) {
        return -1; // End of buffer
    }

    int bit = (reader->buffer[reader->byte_pos] >> reader->bit_pos) & 1;

    reader->bit_pos++;
    if (reader->bit_pos == 8) {
        reader->bit_pos = 0;
        reader->byte_pos++;
    }

    return bit;
}

uint32_t bit_reader_read_bits(BitReader* reader, int num_bits) {
    uint32_t value = 0;
    for (int i = 0; i < num_bits; i++) {
        int bit = bit_reader_read_bit(reader);
        if (bit == -1) {
            return -1; // End of buffer
        }
        value |= (bit << i);
    }
    return value;
}

void bit_reader_align_to_byte(BitReader* reader) {
    if (reader->bit_pos != 0) {
        reader->bit_pos = 0;
        reader->byte_pos++;
    }
}

typedef struct {
    int bfinal;
    int btype;
    int hlit;
    int hdist;
    int hclen;
} DeflateHeader;

DeflateHeader read_deflate_block_header(BitReader* reader){
    DeflateHeader header;
    header.bfinal = bit_reader_read_bit(reader);
    header.btype = bit_reader_read_bits(reader, 2);
    header.hlit = bit_reader_read_bits(reader, 5) + 257;
    header.hdist = bit_reader_read_bits(reader, 5) + 1;
    header.hclen = bit_reader_read_bits(reader, 4) + 4;
    printf("BFINAL = %d\n", header.bfinal);
    printf("BTYPE  = %d\n", header.btype);
    if (header.btype != 2){
        printf("Unsupported BTYPE: %d. Only BTYPE 2 (dynamic Huffman codes) is supported.\n", header.btype);
        return header;
    }
    printf("HLIT   = %d\n", header.hlit);
    printf("HDIST  = %d\n", header.hdist);
    printf("HCLEN  = %d\n", header.hclen);

    return header;
}

void read_code_length_code_lengths(BitReader* reader, int* code_length_code_lengths, int hclen) {
    for (int i = 0; i < hclen; i++){
        int length = bit_reader_read_bits(reader, 3);
        code_length_code_lengths[CODE_LENGTH_ORDER[i]] = length;
    }
}

uint16_t reverse_bits(uint16_t code, byte length) {
    uint16_t reversed = 0;
    for (byte i = 0; i < length; i++) {
        reversed |= ((code >> i) & 1) << (length - 1 - i);
    }
    return reversed;
}

typedef struct {
    uint16_t code;
    byte length;
} HuffmanCode;

void canonical_huffman_codes(HuffmanCode* codes, int* code_lengths, int code_nums) {
    int code_counts[16] = {0};
    for (int i = 0; i < code_nums; i++) {
        if (code_lengths[i] > 0) {
            code_counts[code_lengths[i]]++;
        }
    }
    int next_code[16] = {0};
    for (int bits = 1; bits < 16; bits++) {
        next_code[bits] = (next_code[bits - 1] + code_counts[bits - 1]) << 1;
    }

    for (int i = 0; i < code_nums; i++) {
        if (code_lengths[i] > 0) {
            codes[i].code = reverse_bits(next_code[code_lengths[i]], code_lengths[i]);
            codes[i].length = code_lengths[i];
            next_code[code_lengths[i]]++;
        } else {
            codes[i].code = 0;
            codes[i].length = 0;
        }
    }
}

int huffman_decode_symbol(BitReader* reader, HuffmanCode* codes, int symbol_count) {
    uint16_t code = 0;
    for (int length = 1; length <= 15; length++) {
        int bit = bit_reader_read_bit(reader);
        if (bit == -1) {
            return -1; // End of buffer
        }
        code |= bit << (length - 1);
        for (int i = 0; i < symbol_count; i++) {
            if (codes[i].length == length && codes[i].code == code) {
                return i;
            }
        }
    }
    return -1; // Symbol not found
}

void read_literal_distance_lengths(BitReader* reader, HuffmanCode* code_length_codes, int* total_code_lengths, int total_codes) {
    for (int i = 0; i < total_codes; i++){
        int symbol = huffman_decode_symbol(reader, code_length_codes, 19);
        if (symbol < 0) {
            printf("Error decoding symbol for literal/length code lengths.\n");
            return;
        }
        if (symbol <= 15) {
            total_code_lengths[i] = symbol;
        } else if (symbol == 16) {
            if (i == 0) {
                printf("Error: Repeat code 16 cannot be the first code length.\n");
                return;
            }
            int repeat_count = bit_reader_read_bits(reader, 2) + 3;
            for (int j = 0; j < repeat_count; j++) {
                total_code_lengths[i + j] = total_code_lengths[i - 1];
            }
            i += repeat_count - 1;
        } else if (symbol == 17) {
            int repeat_count = bit_reader_read_bits(reader, 3) + 3;
            for (int j = 0; j < repeat_count; j++) {
                total_code_lengths[i + j] = 0;
            }
            i += repeat_count - 1;
        } else if (symbol == 18) {
            int repeat_count = bit_reader_read_bits(reader, 7) + 11;
            for (int j = 0; j < repeat_count; j++) {
                total_code_lengths[i + j] = 0;
            }
            i += repeat_count - 1;
        }
    }
    
}

void parse_deflate(byte* compressed_data, size_t compressed_size, byte* inflated_data) {
    BitReader bit_reader;
    bit_reader_init(&bit_reader, compressed_data, compressed_size);
    DeflateHeader deflate_header = read_deflate_block_header(&bit_reader);
    int code_length_code_lengths[19] = {0};
    read_code_length_code_lengths(&bit_reader, code_length_code_lengths, deflate_header.hclen);
    HuffmanCode code_length_codes[19] = {0};
    canonical_huffman_codes(code_length_codes, code_length_code_lengths, 19);
    int total_code_lengths[deflate_header.hlit + deflate_header.hdist];
    memset(total_code_lengths, 0, sizeof(total_code_lengths));
    read_literal_distance_lengths(&bit_reader, code_length_codes, total_code_lengths, deflate_header.hlit + deflate_header.hdist);
    HuffmanCode literal_codes[deflate_header.hlit];
    HuffmanCode distance_codes[deflate_header.hdist];
    canonical_huffman_codes(literal_codes, total_code_lengths, deflate_header.hlit);
    canonical_huffman_codes(distance_codes, total_code_lengths + deflate_header.hlit, deflate_header.hdist);
    
}

byte* read_png(byte* buffer, size_t size, byte* pixel_data, byte* compressed_data, size_t* compressed_offset, byte* inflated_data) {
    for (size_t offset = 8; offset < size;) {
        chunk c = read_chunk(buffer, offset);
        if (c.chunk_type == 0x49484452) { // 'IHDR'
            IHDR ihdr = read_IHDR(c);
            printf("Width: %u, Height: %u, Bit Depth: %u, Color Type: %u\n", ihdr.width, ihdr.height, ihdr.bit_depth, ihdr.color_type);
            if (ihdr.bit_depth != 8 || ihdr.color_type != 6) {
                printf("Unsupported PNG format. Only 8-bit depth and RGBA color type are supported.\n");
                return NULL;
            }
        } else if (c.chunk_type == 0x504C5445) { // 'PLTE'
            printf("PLTE chunk found\nnot supported\n");
        } else if (c.chunk_type == 0x49444154) { // 'IDAT'
            read_IDAT(c, compressed_data, *compressed_offset);
            *compressed_offset += c.length;
        } else if (c.chunk_type == 0x49454E44) { // 'IEND'
        }
        offset += 12 + c.length;
    }

    parse_zlib_header(&compressed_data);
    *compressed_offset -= 2;

    parse_deflate(compressed_data, *compressed_offset, inflated_data);

    return pixel_data;
}

int main() {
    char filename[] = "test_paint.png";
    FILE* file = fopen(filename, "rb");

    long size;
    byte* buffer = NULL;
    if (!file) printf("file doesn't exist");
    else {
        fseek(file, 0, SEEK_END);
        size = ftell(file);
        rewind(file);
        buffer = malloc(size);
        fread(buffer, 1, size, file);
        fclose(file);
        bool is_valid_png = check_png_signature(buffer);
        if (is_valid_png) {
            printf("Valid PNG file. size %ld\n", size);
        } else {
            printf("Invalid PNG file.\n");
        }
    }
    
    static byte pixel_data[1024 * 1024]; // Adjust size as needed
    static byte compressed_data[1024 * 1024]; // Adjust size as needed
    static byte inflated_data[1024 * 1024]; // Adjust size as needed
    size_t compressed_offset = 0;
    read_png(buffer, size, pixel_data, compressed_data, &compressed_offset, inflated_data);

    free(buffer);
    return 0;
}