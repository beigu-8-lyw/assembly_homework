/* ============================================================
 * 作业5：用 C 语言实现递归求斐波那契数列
 *
 * 与汇编版本采用相同的算法：
 *   F(0)=0, F(1)=1, F(n)=F(n-1)+F(n-2)
 *   用 memo[] 记忆化，避免朴素递归的指数级重复计算；
 *   n≤100 时 F(100) 需要 69 位二进制，所以用 128 位整数。
 *
 * 编译（MinGW GCC，-O0 便于观察反汇编）：
 *   gcc -O0 -fno-omit-frame-pointer -g fib.c -o fib_c.exe
 * ============================================================ */
#include <stdio.h>

typedef unsigned __int128 u128;   /* GCC 支持的 128 位无符号整数 */

static u128 memo[101];            /* 记忆化：memo[n] = F(n) */
static unsigned char valid[101];  /* valid[n]≠0 表示 memo[n] 已算好 */

/* ------------------------------------------------------------
 * 递归函数 fib
 *   参数：n（0～100）
 *   返回：F(n)
 *   说明：先看记忆表；没有算过才递归调用 fib(n-1)、fib(n-2)。
 * ------------------------------------------------------------ */
u128 fib(int n)
{
    if (n <= 1) {                 /* 递归出口：F(0)=0, F(1)=1 */
        memo[n] = (u128)n;
        valid[n] = 1;
        return memo[n];
    }

    if (valid[n])                 /* 已经计算过，直接返回 */
        return memo[n];

    memo[n] = fib(n - 1) + fib(n - 2);   /* 递归调用 */
    valid[n] = 1;
    return memo[n];
}

/* 输出 128 位无符号整数的十进制形式 */
static void print_u128(u128 x)
{
    char buf[40];
    int i = 0;

    if (x == 0) {
        putchar('0');
        return;
    }
    while (x > 0) {
        buf[i++] = (char)('0' + (int)(x % 10));
        x /= 10;
    }
    while (i > 0)
        putchar(buf[--i]);
}

int main(void)
{
    int n;

    printf("Please input n (1-100): ");
    if (scanf("%d", &n) != 1 || n < 1 || n > 100) {
        printf("Input error! n must be in 1..100.\n");
        return 1;
    }

    printf("F(%d) = ", n);
    print_u128(fib(n));
    printf("\n");
    return 0;
}
