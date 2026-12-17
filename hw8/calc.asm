.8086
DATA SEGMENT PUBLIC 'DATA'
    EXTRN years:BYTE, income:DWORD, staff:WORD
DATA ENDS

CODE SEGMENT PUBLIC 'CODE'
    ASSUME CS:CODE, DS:DATA
    PUBLIC build_table

; DS 指向原始数组，ES 指向表。保留模板中的四个空格。
build_table PROC NEAR
    xor si, si                  ; 年份、收入的字节下标
    xor bx, bx                  ; 人数的字节下标
    xor di, di                  ; 当前记录的起始偏移
    mov cx, 21
next_record:
    mov ax, WORD PTR years[si]
    mov es:[di], ax
    mov ax, WORD PTR years[si+2]
    mov es:[di+2], ax

    mov ax, WORD PTR income[si]
    mov dx, WORD PTR income[si+2]
    mov es:[di+5], ax
    mov es:[di+7], dx
    mov ax, staff[bx]
    mov es:[di+10], ax

    ; DX:AX / 人数，题中每条记录的商都能装入一个字
    mov ax, es:[di+5]
    div WORD PTR es:[di+10]
    mov es:[di+13], ax
    add si, 4
    add bx, 2
    add di, 16
    loop next_record
    ret
build_table ENDP
CODE ENDS
END
