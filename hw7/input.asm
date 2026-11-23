; ============================================================
; 模块 2：input.asm —— 键盘输入
;
; 本模块的 CODE 段与 main.asm 的 CODE 段同名同类，
; 链接后合并成一个段，所以 READ_NUM 是“跨文件、同段”的近过程：
;   main.asm 中的 CALL READ_NUM 生成 E8（近调用），
;   偏移由 LINK 在链接时填入（列表文件中标记为 E）。
; ============================================================
INCLUDE macros.inc

EXTRN BUF:BYTE, CRLF:BYTE

; 用空段声明“借用” main.asm 中的数据段，只为了 ASSUME DS:DATA
DATA SEGMENT PUBLIC 'DATA'
DATA ENDS

CODE SEGMENT PUBLIC 'CODE'
    ASSUME CS:CODE, DS:DATA

    PUBLIC READ_NUM

; ------------------------------------------------------------
; READ_NUM
;   入口：DX = 提示字符串地址
;   出口：AX = 数值；CF = 1 表示输入非法
; ------------------------------------------------------------
READ_NUM PROC NEAR
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV  AH, 09H
    INT  21H                      ; 输出提示

    LEA  DX, BUF
    MOV  AH, 0AH
    INT  21H                      ; 读入一行

    PRINT_STR CRLF                ; 宏展开：LEA DX,CRLF / MOV AH,9 / INT 21H

    MOV  CL, [BUF+1]
    XOR  CH, CH
    JCXZ RN_ERR                   ; 空行

    LEA  SI, BUF+2
    XOR  AX, AX
RN_LOOP:
    MOV  BL, [SI]
    CMP  BL, '0'
    JB   RN_ERR
    CMP  BL, '9'
    JA   RN_ERR

    MOV  DX, 10
    MUL  DX                       ; DX:AX = AX × 10
    TEST DX, DX
    JNZ  RN_ERR                   ; 超过 65535

    SUB  BL, '0'
    XOR  BH, BH
    ADD  AX, BX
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

CODE ENDS
END
