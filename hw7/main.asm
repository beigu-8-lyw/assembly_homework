; ============================================================
; 作业7：多模块实现输出日历
; 模块 1：main.asm —— 栈段、数据段、主程序
;
; 四个源程序的分工：
;   main.asm   栈段 + 数据段 + 主程序（START）
;   input.asm  键盘输入 READ_NUM（与 main.asm 共用 CODE 段）
;   calc.asm   日期计算 IS_LEAP / DAYS_IN_MONTH / GET_START_COL（段 CALC）
;   print.asm  输出 PRINT_DEC / PRINT_HEADER / PRINT_GRID（段 PRINTC）
;   macros.inc 公共宏（PRINT_STR / PUTCH / NEWLINE / PUSH4 / POP4）
; ============================================================
INCLUDE macros.inc

; ---- 其他模块中定义的符号 ----
EXTRN READ_NUM:NEAR
EXTRN DAYS_IN_MONTH:FAR, GET_START_COL:FAR
EXTRN PRINT_HEADER:FAR, PRINT_GRID:FAR

STACK SEGMENT STACK
    DW 200H DUP(?)               ; 1KB 栈
STACK ENDS

; ------------------------------------------------------------
; 数据段：本模块定义全部数据并 PUBLIC，供其他模块 EXTRN
; 其他模块用空的 DATA SEGMENT PUBLIC 'DATA' 声明同一个段，
; 以便 ASSUME DS:DATA；链接时这些同名同类的段会合并。
; ------------------------------------------------------------
DATA SEGMENT PUBLIC 'DATA'
    PUBLIC MSG_YEAR, MSG_MON, MSG_ERR, CRLF, WEEKHEAD
    PUBLIC MNAMEPTR, MDTAB, BUF
    PUBLIC YEAR, MONTH, STARTCOL, DAYS

    MSG_YEAR  DB 'Please input year (1900-2099): $'
    MSG_MON   DB 'Please input month (1-12): $'
    MSG_ERR   DB 'Input error!', 0DH, 0AH, '$'
    CRLF      DB 0DH, 0AH, '$'
    WEEKHEAD  DB 'Su Mo Tu We Th Fr Sa', 0DH, 0AH, '$'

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

    MDTAB     DB 31,28,31,30,31,30,31,31,30,31,30,31

    BUF       DB 6, 0, 6 DUP(0)

    YEAR      DW 0
    MONTH     DW 0
    STARTCOL  DW 0
    DAYS      DW 0
DATA ENDS

; ------------------------------------------------------------
; CODE 段：与 input.asm 的同名段合并成一个段，
; 所以 CALL READ_NUM 是段内近调用（E8）。
; ------------------------------------------------------------
CODE SEGMENT PUBLIC 'CODE'
    ASSUME CS:CODE, DS:DATA, SS:STACK

START:
    MOV  AX, DATA
    MOV  DS, AX

    ; ---- 输入年份并校验 ----
    LEA  DX, MSG_YEAR
    CALL READ_NUM
    JC   INPUT_ERR
    CMP  AX, 1900
    JB   INPUT_ERR
    CMP  AX, 2099
    JA   INPUT_ERR
    MOV  YEAR, AX

    ; ---- 输入月份并校验 ----
    LEA  DX, MSG_MON
    CALL READ_NUM
    JC   INPUT_ERR
    CMP  AX, 1
    JB   INPUT_ERR
    CMP  AX, 12
    JA   INPUT_ERR
    MOV  MONTH, AX

    ; ---- 本月天数：堆栈传参，跨段远调用 ----
    PUSH YEAR
    PUSH MONTH
    CALL FAR PTR DAYS_IN_MONTH
    ADD  SP, 4
    MOV  DAYS, AX

    ; ---- 1 号列号：寄存器传参，跨段远调用 ----
    MOV  BX, YEAR
    MOV  CX, MONTH
    CALL FAR PTR GET_START_COL
    MOV  STARTCOL, AX

    ; ---- 输出 ----
    CALL FAR PTR PRINT_HEADER
    CALL FAR PTR PRINT_GRID

    MOV  AX, 4C00H
    INT  21H

INPUT_ERR:
    PRINT_STR MSG_ERR
    MOV  AX, 4C01H
    INT  21H

CODE ENDS
END START
