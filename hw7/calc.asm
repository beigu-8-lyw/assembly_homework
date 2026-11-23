; ============================================================
; 模块 3：calc.asm —— 日期计算
;
; 本模块使用独立的代码段 CALC，因此 main.asm 调用这里的
; 过程必须用远调用（9A），由 LINK 填入 CALC 的段基址。
; 模块内部 IS_LEAP 是 NEAR，调用它仍是近调用（E8）。
; ============================================================
EXTRN MDTAB:BYTE

DATA SEGMENT PUBLIC 'DATA'
DATA ENDS

CALC SEGMENT PUBLIC 'CODE'
    ASSUME CS:CALC, DS:DATA

    PUBLIC IS_LEAP, DAYS_IN_MONTH, GET_START_COL

; ------------------------------------------------------------
; IS_LEAP：寄存器传参
;   入口：BX = 年    出口：AX = 1 闰年 / 0 平年
;   只破坏 AX，其他寄存器不变
; ------------------------------------------------------------
IS_LEAP PROC NEAR
    PUSH CX
    PUSH DX

    MOV  AX, BX
    XOR  DX, DX
    MOV  CX, 400
    DIV  CX
    TEST DX, DX
    JZ   LEAP_YES

    MOV  AX, BX
    XOR  DX, DX
    MOV  CX, 100
    DIV  CX
    TEST DX, DX
    JZ   LEAP_NO

    MOV  AX, BX
    XOR  DX, DX
    MOV  CX, 4
    DIV  CX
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
; DAYS_IN_MONTH：堆栈传参（远调用，返回地址占 4 字节）
;   调用：PUSH 年 / PUSH 月 / CALL / ADD SP,4
;   出口：AX = 天数
; ------------------------------------------------------------
DAYS_IN_MONTH PROC FAR
    PUSH BP
    MOV  BP, SP
    PUSH BX
    PUSH SI

    MOV  SI, [BP+6]               ; [BP+6] = 月
    MOV  BX, [BP+8]               ; [BP+8] = 年
    CMP  SI, 2
    JNE  DIM_TABLE

    CALL IS_LEAP
    ADD  AX, 28
    JMP  DIM_OUT

DIM_TABLE:
    MOV  SI, OFFSET MDTAB
    ADD  SI, [BP+6]
    DEC  SI
    MOV  AL, [SI]
    XOR  AH, AH

DIM_OUT:
    POP  SI
    POP  BX
    POP  BP
    RET
DAYS_IN_MONTH ENDP

; ------------------------------------------------------------
; GET_START_COL：寄存器传参
;   入口：BX = 年，CX = 月    出口：AX = 列号（0=Sunday）
;   算法：1900-01-01 是星期一，列号 = (天数 + 1) mod 7
; ------------------------------------------------------------
GET_START_COL PROC FAR
    PUSH BP
    MOV  BP, SP
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV  SI, BX                   ; SI = 目标年
    MOV  DX, CX                   ; DX = 目标月
    XOR  DI, DI                   ; DI = 累计天数

    MOV  CX, 1900
GSC_YEAR:
    CMP  CX, SI
    JAE  GSC_MONTHS
    ADD  DI, 365
    MOV  BX, CX
    CALL IS_LEAP
    ADD  DI, AX
    INC  CX
    JMP  GSC_YEAR

GSC_MONTHS:
    MOV  CX, 1
GSC_MLOOP:
    CMP  CX, DX
    JAE  GSC_DONE
    PUSH SI
    PUSH CX
    CALL DAYS_IN_MONTH
    ADD  SP, 4
    ADD  DI, AX
    INC  CX
    JMP  GSC_MLOOP

GSC_DONE:
    MOV  AX, DI
    XOR  DX, DX
    MOV  BX, 7
    DIV  BX
    MOV  AX, DX
    INC  AX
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

CALC ENDS
END
