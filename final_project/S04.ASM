; Stage 04 - Move on timer ticks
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
heading dw 1
actor dw 0C28h
last_tick dw 0
pace dw 3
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
    mov dx,actor
    mov ax,0E40h
    call put_cell
    xor ah,ah
    int 1Ah
    mov last_tick,dx
frame:
    mov di,heading
poll_key:
    mov ah,01h
    int 16h
    jz check_time
    xor ah,ah
    int 16h
    cmp al,27
    jne decode
    jmp quit
decode:
    call direction
check_time:
    xor ah,ah
    int 1Ah
    mov ax,dx
    sub ax,last_tick
    cmp ax,pace
    jb poll_key
    mov last_tick,dx
    mov heading,di
    mov dx,actor
    add dx,heading
    cmp dl,LEFT_W
    jne test_right
    mov dl,RIGHT_W-1
test_right:
    cmp dl,RIGHT_W
    jne test_top
    mov dl,LEFT_W+1
test_top:
    cmp dh,TOP_W
    jne test_bottom
    mov dh,BOTTOM_W-1
test_bottom:
    cmp dh,BOTTOM_W
    jne inside
    mov dh,TOP_W+1
inside:
    xchg dx,actor
    mov ax,0720h
    call put_cell
    mov dx,actor
    mov ax,0E40h
    call put_cell
    jmp frame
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
; DI holds the requested direction. heading is the last executed direction.
direction PROC NEAR
    or al,20h
    cmp ah,48h
    je key_up
    cmp al,'w'
    je key_up
    cmp ah,50h
    je key_down
    cmp al,'s'
    je key_down
    cmp ah,4Bh
    je key_left
    cmp al,'a'
    je key_left
    cmp ah,4Dh
    je key_right
    cmp al,'d'
    je key_right
    ret
key_up:
    mov bx,0FF00h
    jmp apply_dir
key_down:
    mov bx,0100h
    jmp apply_dir
key_left:
    mov bx,0FFFFh
    jmp apply_dir
key_right:
    mov bx,1
    jmp apply_dir
apply_dir:
    mov di,bx
dir_done:
    ret
direction ENDP
GAME ENDS
END start
