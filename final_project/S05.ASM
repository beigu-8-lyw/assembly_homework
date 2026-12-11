; Stage 05 - Draw a snake from an array
; 8086 / MASM 5.0. Coordinates: DH = row, DL = column.
STACKSEG SEGMENT PARA STACK 'STACK'
    dw 128 dup (?)
STACKSEG ENDS
GAME SEGMENT PARA PUBLIC 'CODE'
    ASSUME CS:GAME, DS:GAME, SS:STACKSEG
LEFT_W EQU 19
RIGHT_W EQU 60
TOP_W EQU 3
BOTTOM_W EQU 20
length_ dw 4
body dw 0C28h,0C27h,0C26h,0C25h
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
    call border
    mov cx,length_
    xor si,si
draw_body:
    mov dx,body[si]
    mov ax,0A6Fh
    or si,si
    jnz draw_segment
    mov ax,0E40h
draw_segment:
    call put_cell
    add si,2
    loop draw_body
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
border PROC NEAR
    mov dl,LEFT_W
    mov ax,0B23h
border_h:
    mov dh,TOP_W
    call put_cell
    mov dh,BOTTOM_W
    call put_cell
    inc dl
    cmp dl,RIGHT_W
    jbe border_h
    mov dh,TOP_W+1
border_v:
    mov dl,LEFT_W
    call put_cell
    mov dl,RIGHT_W
    call put_cell
    inc dh
    cmp dh,BOTTOM_W
    jb border_v
    ret
border ENDP
GAME ENDS
END start
