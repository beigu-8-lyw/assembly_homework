; Stage 01 - Place a character
; 8086 / MASM 5.0. Coordinates: DH = row, DL = column.
STACKSEG SEGMENT PARA STACK 'STACK'
    dw 128 dup (?)
STACKSEG ENDS
GAME SEGMENT PARA PUBLIC 'CODE'
    ASSUME CS:GAME, DS:GAME, SS:STACKSEG
start:
    push cs
    pop ds
reset_screen:
    mov ax,0003h
    int 10h
    mov ah,01h
    mov cx,2000h
    int 10h
    mov ax,0B800h
    mov es,ax
    mov dx,0C28h
    mov ax,0E40h
    call put_cell
    xor ah,ah
    int 16h
    jmp quit
quit:
    mov ax,0003h
    int 10h
    mov ax,4C00h
    int 21h

; Write AX (attribute:character) at DX (row:column), preserving registers.
put_cell PROC NEAR
    push bx
    push di
    push ax
    mov al,dh
    mov bl,80
    mul bl
    xor bh,bh
    mov bl,dl
    add ax,bx
    shl ax,1
    mov di,ax
    pop ax
    mov es:[di],ax
    pop di
    pop bx
    ret
put_cell ENDP
GAME ENDS
END start
