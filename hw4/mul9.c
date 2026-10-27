#include <stdio.h>

/* 过程（函数）：输出第 i 行 i*1=i*1  i*2  ...  i*i */
void print_row(int i)
{
    int j;

    for (j = 1; j <= i; j++)                 /* 内层循环：列号 1 -> i */
        printf("%d*%d=%d  ", i, j, i * j);   /* 每个算式后输出两个空格 */

    printf("\n");                            /* 一行结束，换行 */
}

int main(void)
{
    int i;

    printf("The 9*9 table:\n");

    for (i = 9; i >= 1; i--)                 /* 外层循环：行号 9 -> 1 */
        print_row(i);                        /* 过程（函数）调用 */

    return 0;
}
