// Freestanding RV32I; each workload validates a deterministic result at MMIO 0x300.
// Input values are volatile to prevent compile-time evaluation.
typedef unsigned int u32;
static volatile u32 seed = 0x12345678u;
static volatile int values[10] = {9, 1, 7, 2, 5, 0, 8, 3, 6, 4};

__attribute__((noinline)) static u32 crc32(u32 x) {
    u32 crc = ~0u;
    for (unsigned i = 0; i < 32; ++i) {
        u32 bit = (crc ^ x) & 1u;
        crc >>= 1;
        if (bit) crc ^= 0xedb88320u;
        x >>= 1;
    }
    return ~crc;
}

__attribute__((noinline)) static u32 sort(void) {
    int a[10];
    for (int i=0; i<10; ++i) a[i]=values[i];
    for (int i=1; i<10; ++i) {
        int v=a[i], j=i;
        while(j && a[j-1]>v) { a[j]=a[j-1]; --j; }
        a[j]=v;
    }
    u32 h=0;
    for(int i=0; i<10; ++i) h=(h<<3)+h+(u32)a[i];
    return h;
}

// No sibling-call optimization; recursive calls exercise dynamic returns.
__attribute__((noinline)) static u32 fib(u32 n) {
    if(n<2) return n;
    return fib(n-1)+fib(n-2);
}

__attribute__((noinline)) static u32 mul(u32 a,u32 b) {
    u32 r=0;
    while(b) { if(b&1) r+=a; a<<=1; b>>=1; }
    return r;
}
__attribute__((noinline)) static u32 matmul(void) {
    u32 a[4], b[4], c[4], h=0;
    for(int i=0; i<4; ++i) { a[i]=(u32)values[i]+1; b[i]=(u32)values[i+4]+1; }
    for(int i=0; i<2; ++i)
      for(int j=0; j<2; ++j) {
        u32 acc=0;
        for(int k=0; k<2; ++k) acc+=mul(a[2*i+k],b[2*k+j]);
        c[2*i+j]=acc;
      }
    for(int i=0; i<4; ++i) h=(h<<3)+h+c[i];
    return h;
}
u32 workload(void) {
#if WORKLOAD == 0
    return crc32(seed);
#elif WORKLOAD == 1
    return sort();
#elif WORKLOAD == 2
    return fib((seed&3)+6);
#elif WORKLOAD == 3
    return matmul();
#else
#error invalid workload
#endif
}
