CODE SEGMENT
    ASSUME CS:CODE
START:
    CMP AX, 0
    JE  SKIP               ; 条件取反，跳过下面的 JMP
    JMP TARGET             ; 用 JMP（E9，可跨 64K）代替远距离条件跳转
SKIP:
    DW 100 DUP(0)
TARGET:
    MOV AX, 4C00H
    INT 21H
CODE ENDS
END START
