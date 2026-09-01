typedef unsigned char byte;
int main(){
    volatile byte* p = (volatile byte*)500;
    p[0] = 1;
    p[1] = 2;
    p[2] = 3;
    return 0;
}