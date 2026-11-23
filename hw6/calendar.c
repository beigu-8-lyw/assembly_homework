/* ============================================================
 * 作业6：用 C 语言实现“输出日历”，用于查看反汇编
 *
 * 与汇编版本算法完全一致：
 *   - is_leap        判断闰年
 *   - days_in_month  求某月天数
 *   - start_col      求某月 1 号是星期几（0=Sunday）
 *   - main           输入、校验、输出月历
 *
 * 编译（MinGW GCC，-O0 便于观察函数调用和栈帧）：
 *   gcc -O0 -fno-omit-frame-pointer -g calendar.c -o calendar_c.exe
 * ============================================================ */
#include <stdio.h>

static const int mdays[12] = {31, 28, 31, 30, 31, 30,
                              31, 31, 30, 31, 30, 31};

static const char *mnames[12] = {
    "January", "February", "March",     "April",   "May",      "June",
    "July",    "August",   "September", "October", "November", "December"
};

/* 闰年判断：能被 4 整除且不能被 100 整除，或能被 400 整除 */
static int is_leap(int y)
{
    return (y % 4 == 0 && y % 100 != 0) || (y % 400 == 0);
}

/* 某年某月的天数 */
static int days_in_month(int y, int m)
{
    if (m == 2)
        return 28 + is_leap(y);
    return mdays[m - 1];
}

/* 某月 1 号的列号（0=Sunday ... 6=Saturday）
 * 1900-01-01 是星期一，所以 (距 1900-01-01 的天数 + 1) % 7 */
static int start_col(int y, int m)
{
    int days = 0;
    int yy, mm;

    for (yy = 1900; yy < y; yy++)
        days += 365 + is_leap(yy);

    for (mm = 1; mm < m; mm++)
        days += days_in_month(y, mm);

    return (days + 1) % 7;
}

int main(void)
{
    int y, m, col, days, d, i;

    printf("Please input year (1900-2099): ");
    if (scanf("%d", &y) != 1 || y < 1900 || y > 2099) {
        printf("Input error!\n");
        return 1;
    }

    printf("Please input month (1-12): ");
    if (scanf("%d", &m) != 1 || m < 1 || m > 12) {
        printf("Input error!\n");
        return 1;
    }

    printf("\n%d  %s\n", y, mnames[m - 1]);
    printf("Su Mo Tu We Th Fr Sa\n");

    col  = start_col(y, m);
    days = days_in_month(y, m);

    for (i = 0; i < col; i++)
        printf("   ");

    for (d = 1; d <= days; d++) {
        printf("%2d ", d);
        if (++col == 7) {
            col = 0;
            printf("\n");
        }
    }
    if (col != 0)
        printf("\n");

    return 0;
}
