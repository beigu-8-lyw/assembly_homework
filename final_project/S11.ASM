; Stage 11 - Choose difficulty
; 8086 / MASM 5.0. Coordinates: DH = row, DL = column.
STACKSEG SEGMENT PARA STACK 'STACK'
;分配128个字 共256个字节
    dw 128 dup (?)  
STACKSEG ENDS
GAME SEGMENT PARA PUBLIC 'CODE'
    ASSUME CS:GAME, DS:GAME, SS:STACKSEG
LEFT_W EQU 19
RIGHT_W EQU 60
TOP_W EQU 3
BOTTOM_W EQU 20
heading dw 1
CAPACITY EQU (RIGHT_W-LEFT_W-1)*(BOTTOM_W-TOP_W-1)
length_ dw 4
body dw 0C28h,0C27h,0C26h,0C25h, (CAPACITY-4) dup (0)
last_tick dw 0
pace dw 3
seed dw 1
food dw 0
points dw 0
score_msg db 'Score: ',0
end_msg db 'Game over - R: restart   Esc: quit',0
win_msg db 'Board cleared! R: restart   Esc: quit',0
title_msg db 'S N A K E',0
menu_msg db 'Choose  1 Easy    2 Normal    3 Hard',0
keys_msg db 'Arrows / WASD: turn    Esc: quit',0
level_msg db 'Level: ',0
level db '1'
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
    mov dx,081Fh
    mov si,OFFSET title_msg
    call write_text
    mov dx,0B15h
    mov si,OFFSET menu_msg
    call write_text
choose_level:
    xor ah,ah
    int 16h
    cmp al,27
    jne choose_digit
    jmp quit
choose_digit:
    cmp al,'1'
    jb choose_level
    cmp al,'3'
    ja choose_level
    mov level,al
    sub al,'0'
    xor ah,ah
    mov bx,6
    sub bx,ax
    sub bx,ax
    inc bx
    mov pace,bx
    mov ax,0003h
    int 10h
    mov ah,01h
    mov cx,2000h
    int 10h
    mov dx,0113h
    mov si,OFFSET title_msg
    call write_text
    mov dx,012Dh
    mov si,OFFSET level_msg
    call write_text
    mov al,level
    mov ah,0Eh
    call put_cell
    mov dx,1613h
    mov si,OFFSET keys_msg
    call write_text
    call border
    mov heading,1
    mov points,0
    mov length_,4
    mov body[0],0C28h
    mov body[2],0C27h
    mov body[4],0C26h
    mov body[6],0C25h
    call show_score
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
    int 1Ah
    mov seed,dx
    call spawn_food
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
    mov dx,body[0]
    add dx,heading
    cmp dl,LEFT_W
    jbe hit
    cmp dl,RIGHT_W
    jae hit
    cmp dh,TOP_W
    jbe hit
    cmp dh,BOTTOM_W
    jae hit
    mov cx,length_
    cmp dx,food
    je test_body
    dec cx                 ; The tail leaves its cell this frame.
test_body:
    xor si,si
test_segment:
    cmp dx,body[si]
    je hit
    add si,2
    loop test_segment
    jmp advance
hit:
    jmp lost
advance:
    mov bx,length_
    shl bx,1
    mov bp,0               ; BP = 1 if this move grows the snake.
    cmp dx,food
    jne drop_tail
    inc length_
    inc bp
    jmp shift_body
drop_tail:
    sub bx,2
    push dx
    mov dx,body[bx]
    mov ax,0720h
    call put_cell
    pop dx
shift_body:
    mov ax,body[bx-2]
    mov body[bx],ax
    sub bx,2
    jnz shift_body
    push dx
    mov dx,body[2]
    mov ax,0A6Fh
    call put_cell
    pop dx
    mov body[0],dx
    mov ax,0E40h
    call put_cell
    or bp,bp
    jz next_frame
    inc points
    call show_score
    cmp length_,CAPACITY
    jne more_food
    jmp won
more_food:
    call spawn_food
next_frame:
    jmp frame
won:
    mov si,OFFSET win_msg
    jmp result
lost:
    mov si,OFFSET end_msg
result:
    mov dx,0B15h
    call write_text
result_key:
    xor ah,ah
    int 16h
    cmp al,27
    je quit
    or al,20h
    cmp al,'r'
    jne result_key
    jmp reset_screen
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
    mov ax,heading
    neg ax
    cmp ax,bx
    je dir_done
    mov di,bx
dir_done:
    ret
direction ENDP
; Pick a pseudo-random start, then probe at most one board traversal.
; Caller guarantees at least one unoccupied cell.
spawn_food PROC NEAR
    mov ax,seed
    mov bx,25173
    mul bx
    add ax,13849
    mov seed,ax
    xor dx,dx
    mov bx,CAPACITY
    div bx
    mov ax,dx
    mov bl,RIGHT_W-LEFT_W-1
    div bl
    mov dh,al
    mov dl,ah
    add dh,TOP_W+1
    add dl,LEFT_W+1
food_test:
    xor si,si
    mov cx,length_
food_scan:
    cmp dx,body[si]
    je food_next
    add si,2
    loop food_scan
    mov food,dx
    mov ax,0C2Ah
    call put_cell
    ret
food_next:
    inc dl
    cmp dl,RIGHT_W
    jb food_test
    mov dl,LEFT_W+1
    inc dh
    cmp dh,BOTTOM_W
    jb food_test
    mov dh,TOP_W+1
    jmp food_test
spawn_food ENDP
; DS:SI = zero-terminated message, DX = starting cell.
write_text PROC NEAR
text_char:
    mov al,[si]
    inc si
    or al,al
    jz text_done
    mov ah,0Fh
    call put_cell
    inc dl
    jmp text_char
text_done:
    ret
write_text ENDP

show_score PROC NEAR
    mov dx,0213h
    mov si,OFFSET score_msg
    call write_text
    mov di,dx
    mov ax,points
    xor cx,cx
    mov bx,10
score_digit:
    xor dx,dx
    div bx
    push dx
    inc cx
    or ax,ax
    jnz score_digit
    mov dx,di
score_print:
    pop ax
    add al,'0'
    mov ah,0Eh
    call put_cell
    inc dl
    loop score_print
    ret
show_score ENDP
GAME ENDS
;指定程序从 start: 开始执行。
END start
