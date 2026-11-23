; ============================================================
; macros.inc —— 公共宏定义（被 4 个源程序 INCLUDE）
;
; 宏在“汇编阶段”被文本展开，不产生 CALL/RET，也没有栈开销；
; 与过程（子程序）相比：省去调用/返回开销，但每用一次代码就复制一份。
; ============================================================

; 输出以 '$' 结尾的字符串：PRINT_STR MSG_YEAR
PRINT_STR MACRO msg
    LEA  DX, msg
    MOV  AH, 09H
    INT  21H
ENDM

; 输出一个字符：PUTCH 'A'
PUTCH MACRO ch
    MOV  DL, ch
    MOV  AH, 02H
    INT  21H
ENDM

; 输出回车换行（宏可以嵌套调用其他宏）
NEWLINE MACRO
    PUTCH 0DH
    PUTCH 0AH
ENDM

; 依次压栈 4 个寄存器，出栈顺序相反
PUSH4 MACRO r1, r2, r3, r4
    PUSH r1
    PUSH r2
    PUSH r3
    PUSH r4
ENDM

POP4 MACRO r1, r2, r3, r4
    POP  r4
    POP  r3
    POP  r2
    POP  r1
ENDM
