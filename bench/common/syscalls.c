extern char _heap_start;
static char *brk;
void *_sbrk(int n) {
    if (!brk) brk = &_heap_start;
    char *p = brk; brk += n; return p;
}