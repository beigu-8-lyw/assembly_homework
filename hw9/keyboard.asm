; BIOS 键盘回显。DOS EXE 入口的 DS 指向 PSP，PSP:0000 是 INT 20h。
.8086
STACKS SEGMENT STACK
    DW 128 DUP (?)
STACKS ENDS
CODE SEGMENT
    ASSUME CS:CODE
start:
    push ds
    xor ax, ax
    push ax                     ; RETF 返回 PSP:0000
poll_key:
    mov ah, 02h                 ; Shift 不产生普通字符，单独查询状态
    int 16h
    test al, 03h                ; bit 0 右 Shift，bit 1 左 Shift
    jnz finish
    mov ah, 01h                 ; 无按键时继续轮询，不能阻塞等待
    int 16h
    jz poll_key
    xor ah, ah
    int 16h
    test al, al                 ; 跳过没有 ASCII 码的扩展键
    jz poll_key
    cmp al, 0Dh
    jne echo_key
    call put_char
    mov al, 0Ah
echo_key:
    call put_char
    jmp poll_key
finish:
    retf

put_char PROC NEAR
    mov ah, 0Eh
    mov bx, 0007h
    int 10h
    ret
put_char ENDP
CODE ENDS
END start
