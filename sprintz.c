#include <stdio.h>

//CURRENTLY ONLY FOR 16-BIT SENSORS WITH 3 DIMENSIONS
#define DIMENSION_NUM 3
typedef unsigned char byte;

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

void bitWrite(byte *output, int bit_position, short value, int bit_count) {
    for (int i = 0; i < bit_count; i++) {
        if (value & (1 << i)) {
            output[(bit_position + i) / 8] |= 1 << ((bit_position + i) % 8);
        }
    }
}

int getRowBytes(short bit_lengths[DIMENSION_NUM]) {
    int total_bits = 0;
    for (int i = 0; i < DIMENSION_NUM; i++) {
        total_bits += bit_lengths[i];
    }
    return (total_bits + 7) / 8;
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
        short block[8][DIMENSION_NUM];
        short header[DIMENSION_NUM];
        for (int j = 0; j < 8; j++){
            for (int k = 0; k < DIMENSION_NUM; k++){
                block[j][k] = input[i*8+j][k];
            }
        }
        short bit_lengths[DIMENSION_NUM] = {0};
        getBitLength(block, bit_lengths);
        for (int j = 0; j < DIMENSION_NUM; j++) {
            bitWrite(
                output,
                output_position * 8 + j * 4,
                bit_lengths[j],
                4
            );
        }
        rowPacking(block, bit_lengths, output + output_position + 2);

        output_position += 2 + 8 * getRowBytes(bit_lengths);
    }   
}

#define DATA_LENGTH 16


int main(){
    static const short samples1[][3] = {
        {123, 1, 0}, {123, 2, 0}, {123, 3, 1}, {123, 4, 1}, {123, 5, 1}, {124, 6, 0}, {125, 7, 1}, {126, 8, 0}, {123, 9, 0}, {124, 10, 0}, {124, 9, 0}, {124, 9, 1}, {125, 9, 0}, {124, 8, 1}, {123, 7, 0}, {122, 6, 1}
    }; // 16 nums
    static byte byte_output[1024];
    static short deltaOutput[DATA_LENGTH][DIMENSION_NUM];
    static short zigzagOutput[DATA_LENGTH][DIMENSION_NUM];
    deltaEncoding(samples1, DATA_LENGTH, deltaOutput);
    zigzagEncoding(deltaOutput, DATA_LENGTH, zigzagOutput);
    bitPacking(zigzagOutput, DATA_LENGTH, byte_output);
    // static int bitPackingOutput[64];
    // bitPacking(zigzagOutput, 64, output);
    
    for (int i = 0; i < DATA_LENGTH; i++){
        printf("#%d: %02x \n", i, byte_output[i]);
    }
    
    return 0;
}