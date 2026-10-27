DATA SEGMENT
    MSG     DB 'The 9*9 table:', 0DH, 0AH, '$'
    CRLF    DB 0DH, 0AH, '$'
DATA ENDS

STACK SEGMENT STACK
    DW 100H DUP(?)
STACK ENDS

CODE SEGMENT
    ASSUME CS:CODE, DS:DATA, SS:STACK

START:
    MOV AX, DATA
    MOV DS, AX

    LEA DX, MSG
    MOV AH, 09H
    INT 21H                     ; 输出表头

    MOV CX, 9                   ; 外层循环：行号 i = 9, 8, ..., 1

ROW_LOOP:
    MOV BP, CX                  ; BP = i，作为参数传给子过程
    PUSH CX                     ; 保存主过程的循环计数器（子过程会改写 CX）
    CALL PRINT_ROW              ; 调用子过程，输出第 i 行
    POP CX                      ; 恢复主过程的循环计数器
    LOOP ROW_LOOP               ; CX 减 1，继续下一行

    MOV AX, 4C00H
    INT 21H                     ; 返回 DOS

; ------------------------------------------------------------
; 子过程 PRINT_ROW
; 入口参数：BP = 行号 i（1~9）
; 功能：输出 i*1=…  i*2=…  …  i*i=…，然后回车换行
; 说明：子过程使用主过程正在使用的 CX 作内层循环计数器，
;       所以主过程在 CALL 前后用 PUSH/POP 保存和恢复 CX。
; ------------------------------------------------------------
PRINT_ROW PROC
    MOV SI, 1                   ; SI = j，列号从 1 开始
    MOV CX, BP                  ; 内层循环次数 = 行号 i

COLUMN_LOOP:
    PUSH CX                     ; 保存内层循环计数器（PRINT_DEC 会改写 CX）

    MOV AX, BP
    CALL PRINT_DEC              ; 输出 i
    MOV DL, '*'
    MOV AH, 02H
    INT 21H                     ; 输出 '*'

    MOV AX, SI
    CALL PRINT_DEC              ; 输出 j
    MOV DL, '='
    MOV AH, 02H
    INT 21H                     ; 输出 '='

    MOV AX, BP
    MUL SI                      ; DX:AX = i * j（乘积最大 81，DX = 0）
    CALL PRINT_DEC              ; 输出乘积

    MOV DL, ' '
    MOV AH, 02H
    INT 21H                     ; 输出两个空格，隔开各列
    MOV DL, ' '
    MOV AH, 02H
    INT 21H

    INC SI                      ; j++
    POP CX                      ; 恢复内层循环计数器
    LOOP COLUMN_LOOP

    LEA DX, CRLF
    MOV AH, 09H
    INT 21H                     ; 一行结束，回车换行

    RET
PRINT_ROW ENDP

; ------------------------------------------------------------
; 子过程 PRINT_DEC
; 入口参数：AX = 无符号整数
; 功能：把 AX 中的数按十进制输出
; 说明：反复除以 10，余数压栈，最后按相反顺序出栈输出
; ------------------------------------------------------------
PRINT_DEC PROC
    MOV CX, 0                   ; CX = 十进制位数
    MOV BX, 10                  ; 除数为 10
DEC_DIV:
    XOR DX, DX                  ; 被除数高 16 位置 0
    DIV BX                      ; AX = 商，DX = 余数
    PUSH DX                     ; 保存当前最低位
    INC CX
    CMP AX, 0
    JNE DEC_DIV                 ; 商不为 0 则继续除
DEC_OUT:
    POP DX
    ADD DL, '0'                 ; 数值转换为数字字符
    MOV AH, 02H
    INT 21H                     ; 逐位输出
    LOOP DEC_OUT
    RET
PRINT_DEC ENDP

CODE ENDS
END START
