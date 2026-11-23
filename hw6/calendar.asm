; ============================================================
; 作业6：输出日历
;
; 输入：年份 1900-2099、月份 1-12
; 输出：该月的月历，格式如下
;
;     2026  November
;     Su Mo Tu We Th Fr Sa
;      1  2  3  4  5  6  7
;      8  9 10 11 12 13 14
;     ...
;
; 程序结构（三个段，两个代码段）：
;     STACK  栈段
;     DATA   数据段：提示信息、月名表、月天数表、全局变量
;     CODE2  计算与输出段：所有子程序，供 CODE1 段间远调用
;     CODE1  主程序段：输入、校验、按不同方式传参并调度子程序
;
; 参数传递方式（题目要求 3）：
;     READ_NUM        寄存器传参：DX = 提示字符串地址，返回 AX
;     GET_START_COL   寄存器传参：BX = 年，CX = 月，返回 AX = 起始列
;     DAYS_IN_MONTH   堆栈传参：PUSH 年、PUSH 月，返回 AX = 天数
;     PRINT_HEADER    数据段传参：直接读全局变量 YEAR、MONTH
;     PRINT_GRID      数据段传参：直接读全局变量 STARTCOL、DAYS
;
; 跳转与调用（题目要求 4~6）：
;     CODE1 与 CODE2 之间用 FAR 调用（9A 机器码，压入 CS:IP）；
;     CODE2 内部子程序用 NEAR 调用（E8，只压 IP）；
;     条件跳转是短跳转（7x，位移 1 字节，-128~+127），
;     超出范围时改用“条件取反 + JMP”，详见 hw6.md 第 5 节。
; ============================================================

; ------------------------------------------------------------
; 栈段：本程序没有深递归，子程序最多嵌套 3 层，
; 每个栈帧不超过 16 字节，1KB 栈足够。
; ------------------------------------------------------------
STACK SEGMENT STACK
    DW 200H DUP(?)               ; 200H 个字 = 1024 字节
STACK ENDS

; ------------------------------------------------------------
; 数据段
; ------------------------------------------------------------
DATA SEGMENT
    MSG_YEAR  DB 'Please input year (1900-2099): $'
    MSG_MON   DB 'Please input month (1-12): $'
    MSG_ERR   DB 'Input error!', 0DH, 0AH, '$'
    CRLF      DB 0DH, 0AH, '$'
    WEEKHEAD  DB 'Su Mo Tu We Th Fr Sa', 0DH, 0AH, '$'

    ; 月名指针表：第 m 个月的名字地址
    MNAMEPTR  DW MNAME1, MNAME2, MNAME3, MNAME4, MNAME5,  MNAME6
              DW MNAME7, MNAME8, MNAME9, MNAME10, MNAME11, MNAME12
    MNAME1    DB 'January$'
    MNAME2    DB 'February$'
    MNAME3    DB 'March$'
    MNAME4    DB 'April$'
    MNAME5    DB 'May$'
    MNAME6    DB 'June$'
    MNAME7    DB 'July$'
    MNAME8    DB 'August$'
    MNAME9    DB 'September$'
    MNAME10   DB 'October$'
    MNAME11   DB 'November$'
    MNAME12   DB 'December$'

    ; 平年每月天数；二月闰年时由程序 +1
    MDTAB     DB 31,28,31,30,31,30,31,31,30,31,30,31

    BUF       DB 6, 0, 6 DUP(0)  ; 键盘缓冲：最大 6 字符、实际长度、内容

    YEAR      DW 0               ; 全局变量：年
    MONTH     DW 0               ; 全局变量：月
    STARTCOL  DW 0               ; 该月 1 号所在列（0=Su）
    DAYS      DW 0               ; 该月天数
DATA ENDS

; ============================================================
; CODE2：计算与输出段
; ============================================================
CODE2 SEGMENT
    ASSUME CS:CODE2, DS:DATA, SS:STACK

; ------------------------------------------------------------
; 子程序 IS_LEAP
;   参数传递：寄存器
;   入口：BX = 年份
;   出口：AX = 1 表示闰年，0 表示平年
;   说明：只破坏 AX；BX、CX、DX、SI、DI 都保持不变
; ------------------------------------------------------------
IS_LEAP PROC NEAR
    PUSH CX
    PUSH DX

    MOV  AX, BX
    XOR  DX, DX
    MOV  CX, 400
    DIV  CX                      ; 能被 400 整除 → 闰年
    TEST DX, DX
    JZ   LEAP_YES

    MOV  AX, BX
    XOR  DX, DX
    MOV  CX, 100
    DIV  CX                      ; 能被 100 整除但不能被 400 整除 → 平年
    TEST DX, DX
    JZ   LEAP_NO

    MOV  AX, BX
    XOR  DX, DX
    MOV  CX, 4
    DIV  CX                      ; 能被 4 整除 → 闰年
    TEST DX, DX
    JZ   LEAP_YES

LEAP_NO:
    XOR  AX, AX
    JMP  LEAP_OUT
LEAP_YES:
    MOV  AX, 1
LEAP_OUT:
    POP  DX
    POP  CX
    RET
IS_LEAP ENDP

; ------------------------------------------------------------
; 子程序 DAYS_IN_MONTH
;   参数传递：堆栈（远调用，返回地址占 4 字节）
;     调用方式：PUSH 年
;               PUSH 月
;               CALL FAR PTR DAYS_IN_MONTH
;               ADD  SP, 4
;   出口：AX = 该月天数
;   说明：只破坏 AX
; ------------------------------------------------------------
DAYS_IN_MONTH PROC FAR
    PUSH BP
    MOV  BP, SP
    PUSH BX
    PUSH SI

    MOV  SI, [BP+6]              ; 远调用：[BP+2]=IP, [BP+4]=CS, [BP+6]=月
    MOV  BX, [BP+8]              ; [BP+8] = 年
    CMP  SI, 2
    JNE  DIM_TABLE

    ; ---- 二月：28 + 闰年标志 ----
    CALL IS_LEAP                 ; AX = 1/0
    ADD  AX, 28
    JMP  DIM_OUT

DIM_TABLE:
    MOV  SI, OFFSET MDTAB
    ADD  SI, [BP+6]              ; SI = &MDTAB[月]
    DEC  SI                      ; 下标从 0 开始
    MOV  AL, [SI]
    XOR  AH, AH

DIM_OUT:
    POP  SI
    POP  BX
    POP  BP
    RET
DAYS_IN_MONTH ENDP

; ------------------------------------------------------------
; 子程序 GET_START_COL
;   参数传递：寄存器
;   入口：BX = 年，CX = 月
;   出口：AX = 该月 1 号的列号（0=Sunday ... 6=Saturday）
;   算法：1900-01-01 是星期一。先算出目标月 1 号距 1900-01-01
;         的天数 D，则列号 = (D + 1) mod 7。
;   说明：内部用寄存器 DI 累加天数，用堆栈方式调用 DAYS_IN_MONTH
; ------------------------------------------------------------
GET_START_COL PROC FAR
    PUSH BP
    MOV  BP, SP
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV  SI, BX                  ; SI = 目标年
    MOV  DX, CX                  ; DX = 目标月
    XOR  DI, DI                  ; DI = 从 1900-01-01 起的天数

    ; ---- 累加 1900 年到目标年之前所有整年的天数 ----
    MOV  CX, 1900
GSC_YEAR:
    CMP  CX, SI
    JAE  GSC_MONTHS
    ADD  DI, 365
    MOV  BX, CX
    CALL IS_LEAP                 ; 近调用，AX = 1/0
    ADD  DI, AX
    INC  CX
    JMP  GSC_YEAR

    ; ---- 累加目标年 1 月到目标月之前所有整月的天数 ----
GSC_MONTHS:
    MOV  CX, 1
GSC_MLOOP:
    CMP  CX, DX
    JAE  GSC_DONE
    PUSH SI                      ; 年
    PUSH CX                      ; 月
    CALL DAYS_IN_MONTH           ; 堆栈传参
    ADD  SP, 4
    ADD  DI, AX
    INC  CX
    JMP  GSC_MLOOP

GSC_DONE:
    MOV  AX, DI
    XOR  DX, DX
    MOV  BX, 7
    DIV  BX                      ; DX = 天数 mod 7
    MOV  AX, DX
    INC  AX                      ; 星期一 → 列 1
    CMP  AX, 7
    JB   GSC_RET
    SUB  AX, 7
GSC_RET:
    POP  DI
    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  BP
    RET
GET_START_COL ENDP

; ------------------------------------------------------------
; 子程序 PRINT_DEC
;   参数传递：寄存器
;   入口：AX = 无符号整数
;   功能：按十进制输出（不补前导 0）
;   说明：反复除以 10，余数压栈，再逆序输出；
;         破坏 AX、BX、CX、DX，不改变 SI、DI
; ------------------------------------------------------------
PRINT_DEC PROC NEAR
    MOV  CX, 0
    MOV  BX, 10
PD_DIV:
    XOR  DX, DX
    DIV  BX
    PUSH DX
    INC  CX
    CMP  AX, 0
    JNE  PD_DIV
PD_OUT:
    POP  DX
    ADD  DL, '0'
    MOV  AH, 02H
    INT  21H
    LOOP PD_OUT
    RET
PRINT_DEC ENDP

; ------------------------------------------------------------
; 子程序 PRINT_HEADER
;   参数传递：数据段（直接读 YEAR、MONTH）
;   功能：输出空行、年份、月名、星期标题行
; ------------------------------------------------------------
PRINT_HEADER PROC FAR
    PUSH AX
    PUSH DX
    PUSH SI

    LEA  DX, CRLF
    MOV  AH, 09H
    INT  21H                     ; 空一行

    MOV  AX, YEAR
    CALL PRINT_DEC               ; 输出年份

    MOV  DL, ' '
    MOV  AH, 02H
    INT  21H
    INT  21H                     ; 两个空格

    MOV  SI, MONTH
    DEC  SI
    SHL  SI, 1                   ; 月名指针表每项 2 字节
    MOV  DX, MNAMEPTR[SI]
    MOV  AH, 09H
    INT  21H                     ; 输出月名

    LEA  DX, CRLF
    MOV  AH, 09H
    INT  21H

    LEA  DX, WEEKHEAD
    MOV  AH, 09H
    INT  21H                     ; 输出 "Su Mo Tu We Th Fr Sa"

    POP  SI
    POP  DX
    POP  AX
    RET
PRINT_HEADER ENDP

; ------------------------------------------------------------
; 子程序 PRINT_GRID
;   参数传递：数据段（直接读 STARTCOL、DAYS）
;   功能：输出月历主体。每个日期占 3 列（右对齐 + 空格），
;         1 号之前的列用空格补齐，每 7 个日期换行。
;   说明：SI = 当前日期，DI = 当前列号；PRINT_DEC 不会破坏它们
; ------------------------------------------------------------
PRINT_GRID PROC FAR
    PUSH AX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV  DI, STARTCOL            ; DI = 当前列号
    MOV  CX, STARTCOL
    JCXZ PG_DAYS                 ; 1 号正好在星期日，不用补空格
PG_BLANK:
    MOV  DL, ' '
    MOV  AH, 02H
    INT  21H
    INT  21H
    INT  21H                     ; 每个空列输出 3 个空格
    LOOP PG_BLANK

PG_DAYS:
    MOV  SI, 1                   ; SI = 日期
PG_LOOP:
    CMP  SI, DAYS
    JA   PG_END
    CMP  SI, 10
    JAE  PG_TWO
    MOV  DL, ' '
    MOV  AH, 02H
    INT  21H                     ; 一位数前面补一个空格
PG_TWO:
    MOV  AX, SI
    CALL PRINT_DEC
    MOV  DL, ' '
    MOV  AH, 02H
    INT  21H                     ; 日期后跟一个空格

    INC  DI
    CMP  DI, 7
    JB   PG_NEXT
    LEA  DX, CRLF
    MOV  AH, 09H
    INT  21H                     ; 满 7 列换行
    XOR  DI, DI
PG_NEXT:
    INC  SI
    JMP  PG_LOOP

PG_END:
    CMP  DI, 0
    JNE  PG_NEWLINE
    JMP  PG_OUT                  ; 条件取反 + JMP：避免条件跳转超范围
PG_NEWLINE:
    LEA  DX, CRLF
    MOV  AH, 09H
    INT  21H                     ; 最后一行没排满，补一个换行
PG_OUT:
    POP  DI
    POP  SI
    POP  DX
    POP  AX
    RET
PRINT_GRID ENDP

CODE2 ENDS

; ============================================================
; CODE1：主程序段
; ============================================================
CODE1 SEGMENT
    ASSUME CS:CODE1, DS:DATA, SS:STACK

; ------------------------------------------------------------
; 子程序 READ_NUM
;   参数传递：寄存器
;   入口：DX = 提示字符串地址
;   出口：AX = 读入的数值；CF = 1 表示输入非法
;   说明：调用 DOS 的 0AH 功能读一行，再逐字符转成数值；
;         空行、非数字、超过 65535 都算非法
; ------------------------------------------------------------
READ_NUM PROC NEAR
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV  AH, 09H
    INT  21H                     ; 输出提示

    LEA  DX, BUF
    MOV  AH, 0AH
    INT  21H                     ; 读入一行（最多 6 个字符）

    LEA  DX, CRLF
    MOV  AH, 09H
    INT  21H

    MOV  CL, [BUF+1]
    XOR  CH, CH
    JCXZ RN_ERR                  ; 空行

    LEA  SI, BUF+2
    XOR  AX, AX                  ; AX = 转换结果
RN_LOOP:
    MOV  BL, [SI]
    CMP  BL, '0'
    JB   RN_ERR
    CMP  BL, '9'
    JA   RN_ERR

    MOV  DX, 10
    MUL  DX                      ; DX:AX = AX × 10
    TEST DX, DX
    JNZ  RN_ERR                  ; 超过 65535

    SUB  BL, '0'
    XOR  BH, BH
    ADD  AX, BX                  ; AX = AX × 10 + 当前位
    INC  SI
    LOOP RN_LOOP

    CLC
    JMP  RN_OUT
RN_ERR:
    STC
RN_OUT:
    POP  SI
    POP  DX
    POP  CX
    POP  BX
    RET
READ_NUM ENDP

; ------------------------------------------------------------
; 主程序
; ------------------------------------------------------------
START:
    MOV  AX, DATA
    MOV  DS, AX

    ; ---- 输入年份并校验 1900-2099 ----
    LEA  DX, MSG_YEAR
    CALL READ_NUM
    JC   INPUT_ERR
    CMP  AX, 1900
    JB   INPUT_ERR
    CMP  AX, 2099
    JA   INPUT_ERR
    MOV  YEAR, AX

    ; ---- 输入月份并校验 1-12 ----
    LEA  DX, MSG_MON
    CALL READ_NUM
    JC   INPUT_ERR
    CMP  AX, 1
    JB   INPUT_ERR
    CMP  AX, 12
    JA   INPUT_ERR
    MOV  MONTH, AX

    ; ---- 求本月天数：堆栈传参，段间远调用 ----
    PUSH YEAR
    PUSH MONTH
    CALL FAR PTR DAYS_IN_MONTH
    ADD  SP, 4
    MOV  DAYS, AX

    ; ---- 求 1 号的列号：寄存器传参，段间远调用 ----
    MOV  BX, YEAR
    MOV  CX, MONTH
    CALL FAR PTR GET_START_COL
    MOV  STARTCOL, AX

    ; ---- 输出表头：数据段传参，段间远调用 ----
    CALL FAR PTR PRINT_HEADER

    ; ---- 输出月历主体：数据段传参，段间远调用 ----
    CALL FAR PTR PRINT_GRID

    MOV  AX, 4C00H
    INT  21H                     ; 正常返回 DOS

INPUT_ERR:
    LEA  DX, MSG_ERR
    MOV  AH, 09H
    INT  21H
    MOV  AX, 4C01H
    INT  21H                     ; 输入非法，带错误码返回

CODE1 ENDS

END START
