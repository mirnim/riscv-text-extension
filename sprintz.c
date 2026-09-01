// #include <stdio.h>

//CURRENTLY ONLY FOR 16-BIT SENSORS WITH 3 DIMENSIONS
#define DIMENSION_NUM 3
typedef unsigned char byte;
static volatile byte* debug_output = (volatile byte*)1000; //1 is delta, 2 is zigzag, 3 is bitpacking

void deltaEncoding(const short input[][DIMENSION_NUM], int sample_count, short output[][DIMENSION_NUM]) {
    for (int d = 0; d < DIMENSION_NUM; d++) output[0][d] = input[0][d];
    for (int i = 1; i < sample_count; i++) {
        for (int d = 0; d < DIMENSION_NUM; d++) {
            output[i][d] = input[i][d] - input[i-1][d];
        }
    }
}

void zigzagEncoding(const short input[][DIMENSION_NUM], int input_count, short output[][DIMENSION_NUM]) {
    for (int i = 0; i < input_count; i++){
        for (int j = 0; j < DIMENSION_NUM; j++) {
            output[i][j] = (input[i][j] << 1) ^ (input[i][j] >> 15);
        }
    }
}

void getBitLength(const short input[8][DIMENSION_NUM], short output[DIMENSION_NUM]) {
    short results[DIMENSION_NUM] = {0};
    for (int i = 0; i < 8; i++){
        for (int j = 0; j < DIMENSION_NUM; j++){
            results[j] |= input[i][j];
        }
    }
    for (int i = 0; i < DIMENSION_NUM; i++){
        while (results[i] > 0){
            output[i]++;
            results[i] >>= 1;
        }
    }
}

static inline void bitWrite(byte *output, int bit_position, unsigned short value, int bit_count) {
    int byte_pos = bit_position >> 3;
    int bit_offset = bit_position & 7;

    value &= (1u << bit_count) - 1;

    if (bit_offset + bit_count <= 8) {
        output[byte_pos] |= (byte)(value << (8 - bit_offset - bit_count));
    } 
    else {
        int first_bits = 8 - bit_offset;
        int remaining = bit_count - first_bits;

        output[byte_pos] |= (byte)(value >> remaining);

        output[byte_pos + 1] |= (byte)(value << (8 - remaining));
    }
}

int getRowBytes(short bit_lengths[DIMENSION_NUM]) {

    int total_bits = 0;

    for (int i = 0; i < DIMENSION_NUM; i++)
        total_bits += bit_lengths[i];

    return (total_bits + 7)/8;
}

void rowPacking(short input[][DIMENSION_NUM], short bit_lengths[DIMENSION_NUM], byte output[]) {
    int row_bytes = getRowBytes(bit_lengths);
    for (int i = 0; i < 8; i++) {
        int bit_position = 0;
        for (int j = 0; j < DIMENSION_NUM; j++) {
            bitWrite(output, bit_position, input[i][j], bit_lengths[j]);
            bit_position += bit_lengths[j];
        }
        output += row_bytes;
    }
}

void bitPacking(short input[][DIMENSION_NUM], int input_count, byte output[]) {
    int output_position = 0;
    for (int i = 0; i < input_count/8; i++){
        debug_output[0] = 4;
        short block[8][DIMENSION_NUM];
        for (int j = 0; j < 8; j++){
            for (int k = 0; k < DIMENSION_NUM; k++){
                block[j][k] = input[i*8+j][k];
            }
        }
        debug_output[0] = 5;
        short bit_lengths[DIMENSION_NUM] = {0};
        getBitLength(block, bit_lengths);
        debug_output[0] = 6;
        short header = 0;
        for (int j = 0; j < DIMENSION_NUM; j++) {
            header |= (bit_lengths[j] & 0xF) << (12 - j * 4); //CHANGE WHEN NOT 16 BITS
        }
        debug_output[0] = 7;
        output[output_position] = (header >> 8) & 0xFF;
        output[output_position + 1] = header & 0xFF;
        debug_output[0] = 8;
        rowPacking(block, bit_lengths, output + output_position + 2);
        debug_output[0] = 9;
        output_position += 2 + 8 * getRowBytes(bit_lengths);
    }   
}

#define DATA_LENGTH 16


int main(){
    static const short samples1[][3] = {
        {123, 1, 0}, {123, 2, 0}, {123, 3, 1}, {123, 4, 1}, {123, 5, 1}, {124, 6, 0}, {125, 7, 1}, {126, 8, 0}, {123, 9, 0}, {124, 10, 0}, {124, 9, 0}, {124, 9, 1}, {125, 9, 0}, {124, 8, 1}, {123, 7, 0}, {122, 6, 1}
    }; // 16 nums
    // static byte byte_output[1024];
    byte* byte_output = (byte*)500;
    for (int i = 0; i < 64; i++) byte_output[i] = 0;
    static short deltaOutput[DATA_LENGTH][DIMENSION_NUM];
    static short zigzagOutput[DATA_LENGTH][DIMENSION_NUM];
    debug_output[0] = 1;
    deltaEncoding(samples1, DATA_LENGTH, deltaOutput);
    debug_output[0] = 2;
    zigzagEncoding(deltaOutput, DATA_LENGTH, zigzagOutput);
    debug_output[0] = 3;
    bitPacking(zigzagOutput, DATA_LENGTH, byte_output);
    debug_output[0] = 10;
    // static int bitPackingOutput[64];
    // bitPacking(zigzagOutput, 64, output);
    
    // for (int i = 0; i < DATA_LENGTH; i++){
    //     printf("#%d: %08b ", i, byte_output[i]);
    //     if (i%2) printf("\n");
    // }
    
    return 0;
}