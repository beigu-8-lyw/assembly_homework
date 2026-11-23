; ============================================================
; calltest 演示程序（主模块 callm.asm）
; 三种调用方式各一次，用于单步观察 CS、IP、SP 和栈内容：
;   ① CALL LOCAL_PROC     同段、同文件     → E8
;   ② CALL REMOTE_NEAR    同段、跨文件     → E8 + 外部重定位
;   ③ CALL REMOTE_FAR     跨段、跨文件     → 9A + 外部重定位
; ============================================================
EXTRN REMOTE_NEAR:NEAR
EXTRN REMOTE_FAR:FAR

STACK SEGMENT STACK
    DW 100H DUP(?)
STACK ENDS

CODE SEGMENT PUBLIC 'CODE'
    ASSUME CS:CODE, SS:STACK

START:
    CALL LOCAL_PROC
    CALL REMOTE_NEAR
    CALL FAR PTR REMOTE_FAR
    MOV  AX, 4C00H
    INT  21H

LOCAL_PROC PROC NEAR
    MOV  AX, 1111H
    RET
LOCAL_PROC ENDP

CODE ENDS
END START
