/* Turbo C++ for DOS, 16-bit small model. Compile as C with tcc -ms -B check.c */
#include <dos.h>
#include <stdio.h>

static volatile unsigned char overflowed;

static void interrupt far on_overflow(void)
{
    overflowed = 1;
}

static void check_add(int left, int right)
{
    int sum;
    void interrupt far (*previous)(void);

    previous = getvect(4);
    overflowed = 0;
    setvect(4, on_overflow);
    asm mov ax, left
    asm add ax, right
    asm into
    asm mov sum, ax
    setvect(4, previous);

    if (overflowed)
        printf("%d + (%d) : overflow!\n", left, right);
    else
        printf("%d + (%d) = %d (OK)\n", left, right, sum);
}

int main(void)
{
    check_add(100, 23);
    check_add(32767, 1);
    check_add(-32767 - 1, -1);
    return 0;
}
