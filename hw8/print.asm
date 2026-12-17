.8086
CODE SEGMENT PUBLIC 'CODE'
    ASSUME CS:CODE
    PUBLIC show_table

; ES 指向 TABLE。切换文本模式后，用 DS 读取表，ES 写彩色显存。
show_table PROC NEAR
    push ds
    push es
    mov ax, 0003h
    int 10h
    pop ds
    mov ax, 0B800h
    mov es, ax
    cld
    xor si, si
    mov bp, 170                 ; 第 1 行第 5 列，从 0 开始编号
next_row:
    mov di, bp
    mov cx, 4
    mov ah, 04h                 ; 黑底红字
year_digit:
    lodsb
    stosw
    loop year_digit
    sub si, 4

    mov di, bp
    add di, 40
    mov ax, [si+5]
    mov dx, [si+7]
    call print_uint

    mov di, bp
    add di, 80
    mov ax, [si+10]
    xor dx, dx
    call print_uint

    mov di, bp
    add di, 120
    mov ax, [si+13]
    xor dx, dx
    call print_uint

    add bp, 160
    add si, 16
    cmp si, 21*16
    jb next_row
    mov dx, 1800h               ; DOS 提示符移到末行
    mov bh, 0
    mov ah, 02h
    int 10h
    pop ds
    ret
show_table ENDP

; DX:AX 为无符号双字，ES:DI 为显示位置。
; 先除高字，把余数与低字拼起来再除，避免一次 DIV 的商超出 16 位。
print_uint PROC NEAR
    push si
    mov bx, 10
    xor cx, cx
split_digit:
    mov si, ax
    mov ax, dx
    xor dx, dx
    div bx
    xchg ax, si
    div bx
    push dx
    mov dx, si
    inc cx
    test dx, dx
    jnz split_digit
    test ax, ax
    jnz split_digit
write_digit:
    pop ax
    add al, '0'
    mov ah, 04h
    stosw
    loop write_digit
    pop si
    ret
print_uint ENDP
CODE ENDS
END
