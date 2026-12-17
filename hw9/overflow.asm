; 8086 实模式，有符号 16 位加法。仅在测试时替换 4 号中断向量。
.8086
STACKS SEGMENT STACK
    DW 128 DUP (?)
STACKS ENDS
DATA SEGMENT
    overflowed DB 0
    normal_msg DB '100 + 23 = 123 (OK)',13,10,'$'
    upper_msg  DB '32767 + 1 : overflow!',13,10,'$'
    lower_msg  DB '-32768 + (-1) : overflow!',13,10,'$'
    error_msg  DB 'Unexpected result!',13,10,'$'
DATA ENDS
CODE SEGMENT
    ASSUME CS:CODE, DS:DATA
start:
    mov ax, DATA
    mov ds, ax
    xor ax, ax
    mov es, ax
    ; 向量表中 4 号入口为 0000:0010，低字偏移，高字段址
    pushf
    cli
    push WORD PTR es:[10h]
    push WORD PTR es:[12h]
    mov WORD PTR es:[10h], OFFSET on_overflow
    mov es:[12h], cs

    ; 整个测试期间不调用 DOS，先保存检测结果再恢复向量
    mov ax, 100
    add ax, 23
    into
    mov bl, overflowed
    mov cx, ax
    mov overflowed, 0
    mov ax, 7FFFh
    add ax, 1
    into
    mov bh, overflowed
    mov overflowed, 0
    mov ax, 8000h
    add ax, -1
    into

    pop WORD PTR es:[12h]
    pop WORD PTR es:[10h]
    popf
    cmp cx, 123
    jne failed
    cmp bx, 0100h
    jne failed
    cmp overflowed, 1
    jne failed
    mov dx, OFFSET normal_msg
    call display
    mov dx, OFFSET upper_msg
    call display
    mov dx, OFFSET lower_msg
    call display
    mov ax, 4C00h
    int 21h
failed:
    mov dx, OFFSET error_msg
    call display
    mov ax, 4C01h
    int 21h

; INTO 只在 OF=1 时进入此处。DS 仍指向本程序数据段。
on_overflow PROC FAR
    mov overflowed, 1
    iret
on_overflow ENDP

display PROC NEAR
    mov ah, 09h
    int 21h
    ret
display ENDP
CODE ENDS
END start
