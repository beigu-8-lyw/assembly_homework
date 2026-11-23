; ============================================================
; 模块 4：print.asm —— 输出
;
; 使用独立代码段 PRINTC，main.asm 调用这里的过程是远调用（9A）。
; 模块内部 PRINT_HEADER / PRINT_GRID 调用 PRINT_DEC 是近调用（E8）。
; 本模块大量使用 macros.inc 中的宏：PRINT_STR、PUTCH、PUSH4、POP4。
; ============================================================
INCLUDE macros.inc

EXTRN YEAR:WORD, MONTH:WORD, STARTCOL:WORD, DAYS:WORD
EXTRN MNAMEPTR:WORD, WEEKHEAD:BYTE, CRLF:BYTE

DATA SEGMENT PUBLIC 'DATA'
DATA ENDS

PRINTC SEGMENT PUBLIC 'CODE'
    ASSUME CS:PRINTC, DS:DATA

    PUBLIC PRINT_DEC, PRINT_HEADER, PRINT_GRID

; ------------------------------------------------------------
; PRINT_DEC：寄存器传参，AX = 无符号数，按十进制输出
; 破坏 AX、BX、CX、DX；不改变 SI、DI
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
; PRINT_HEADER：数据段传参（读 YEAR、MONTH）
; ------------------------------------------------------------
PRINT_HEADER PROC FAR
    PUSH4 AX, DX, SI, DI

    PRINT_STR CRLF                ; 空一行
    MOV  AX, YEAR
    CALL PRINT_DEC                ; 年份
    PUTCH ' '
    PUTCH ' '

    MOV  SI, MONTH
    DEC  SI
    SHL  SI, 1
    MOV  DX, MNAMEPTR[SI]
    MOV  AH, 09H
    INT  21H                      ; 月名

    PRINT_STR CRLF
    PRINT_STR WEEKHEAD            ; 星期标题行

    POP4 AX, DX, SI, DI
    RET
PRINT_HEADER ENDP

; ------------------------------------------------------------
; PRINT_GRID：数据段传参（读 STARTCOL、DAYS）
;   SI = 当前日期，DI = 当前列号
; ------------------------------------------------------------
PRINT_GRID PROC FAR
    PUSH4 AX, DX, SI, DI

    MOV  DI, STARTCOL
    MOV  CX, STARTCOL
    JCXZ PG_DAYS
PG_BLANK:
    PUTCH ' '
    PUTCH ' '
    PUTCH ' '                     ; 每个空列 3 个空格
    LOOP PG_BLANK

PG_DAYS:
    MOV  SI, 1
PG_LOOP:
    CMP  SI, DAYS
    JA   PG_END
    CMP  SI, 10
    JAE  PG_TWO
    PUTCH ' '
PG_TWO:
    MOV  AX, SI
    CALL PRINT_DEC
    PUTCH ' '

    INC  DI
    CMP  DI, 7
    JB   PG_NEXT
    PRINT_STR CRLF
    XOR  DI, DI
PG_NEXT:
    INC  SI
    JMP  PG_LOOP

PG_END:
    CMP  DI, 0
    JNE  PG_NEWLINE
    JMP  PG_OUT
PG_NEWLINE:
    NEWLINE                       ; 宏嵌套：NEWLINE → 两次 PUTCH
PG_OUT:
    POP4 AX, DX, SI, DI
    RET
PRINT_GRID ENDP

PRINTC ENDS
END
