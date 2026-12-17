; =============================================================================
; Stage 11 - 贪吃蛇完整版
;
; 【阅读前必看：本程序的 3 个核心小约定】
; 1. 屏幕坐标存在 DX 里：高字节 DH = 行号(0~24)，低字节 DL = 列号(0~79)。
;    例如 0C28h 表示：第 0Ch(12) 行，第 28h(40) 列。
; 2. 移动方向存在 heading 里，直接加到坐标 DX 上就能算出下一步位置：
;    - 向右：0001h（列+1）     - 向左：0FFFFh（即 -1，列-1）
;    - 向下：0100h（行+1）     - 向上：0FF00h（即 -256，行-1）
; 3. 画面直接写显存（段地址 B800h）：80x25 文本屏幕上每个格子占 2 字节，
;    低字节 AL = 字符 ASCII 码，高字节 AH = 颜色属性。
; =============================================================================

; --------------------------- 1. 堆栈段 ---------------------------------------
STACKSEG SEGMENT PARA STACK 'STACK'
    ; 分配 128 个字（共 256 字节）作为栈空间，用来保存子程序返回地址和临时数据
    dw 128 dup (?)
STACKSEG ENDS

; --------------------------- 2. 代码段与数据区 -------------------------------
; 本程序把“数据”和“代码”放在同一个段里，方便寻址
GAME SEGMENT PARA PUBLIC 'CODE'
    ASSUME CS:GAME, DS:GAME, SS:STACKSEG

; --- 围墙边界常量---
LEFT_W   EQU 19                ; 左墙所在的列号
RIGHT_W  EQU 60                ; 右墙所在的列号
TOP_W    EQU 3                 ; 上墙所在的行号
BOTTOM_W EQU 20                ; 下墙所在的行号

; --- 游戏状态变量 ---
heading   dw 1                 ; 当前实际移动方向（初始为 1，表示向右）
; 围墙内部能活动的格子总数 = 宽(40列) * 高(16行) = 640 格，也是蛇的最大长度
CAPACITY EQU (RIGHT_W-LEFT_W-1)*(BOTTOM_W-TOP_W-1)
length_   dw 4                 ; 蛇当前的节数（初始 4 节；加下划线是避开 MASM 关键字 LENGTH）
; 蛇身坐标数组：每节占 1 个字(2字节)，body[0] 是蛇头，依次往后到蛇尾
; 初始 4 节都在第 12 行(0Ch)，列号从 40(28h) 到 37(25h)，其余空位填 0
body      dw 0C28h,0C27h,0C26h,0C25h, (CAPACITY-4) dup (0)
last_tick dw 0                 ; 上一次蛇移动时的系统时钟计数（用来控制游戏速度）
pace      dw 3                 ; 蛇每走一步需要等待的时钟节拍数（越小走得越快）
seed      dw 1                 ; 随机数种子（用来随机生成食物位置）
food      dw 0                 ; 当前食物的坐标（DH=行，DL=列）
points    dw 0                 ; 当前得分（每吃一个食物 +1）

; --- 界面文字---
score_msg db 'Score: ',0
end_msg   db 'Game over - R: restart   Esc: quit',0
win_msg   db 'Board cleared! R: restart   Esc: quit',0
title_msg db 'S N A K E',0
menu_msg  db 'Choose  1 Easy    2 Normal    3 Hard',0
keys_msg  db 'Arrows / WASD: turn    Esc: quit',0
level_msg db 'Level: ',0
level     db '1'               ; 保存玩家选择的难度字符（'1'/'2'/'3'），用于显示在界面上

; =========================== 3. 程序入口与难度菜单 ===========================
start:
    ; 因为数据就放在代码段里，所以要让数据段寄存器 DS = 代码段寄存器 CS
    ; 8086 不允许直接 mov ds, cs
    push cs
    pop ds

reset_screen:
    ; --- 清屏并设置显示模式 ---
    mov ax,0003h               ; BIOS 10h 中断 00h 号功能：设为 80x25 彩色文本模式（同时清屏）
    int 10h
    mov ah,01h                 ; BIOS 10h 中断 01h 号功能：设置光标形状
    mov cx,2000h               ; CH 的第 5 位置 1（20h）表示隐藏闪烁的光标，让画面更干净
    int 10h

    ; --- 让附加段寄存器 ES 指向显存首地址 B800h ---
    mov ax,0B800h
    mov es,ax

    ; --- 显示开始菜单 ---
    mov dx,081Fh               ; 坐标：第 8 行，第 31 列（08h=8, 1Fh=31）
    mov si,OFFSET title_msg    ; 指向标题字符串 "S N A K E"
    call write_text
    mov dx,0B15h               ; 坐标：第 11 行，第 21 列（0Bh=11, 15h=21）
    mov si,OFFSET menu_msg     ; 指向难度选择提示文字
    call write_text

choose_level:
    ; --- 等待玩家按键选择难度或退出 ---
    xor ah,ah                  ; AH=00h，BIOS 16h 中断：阻塞等待按键（结果 AL=ASCII码，AH=扫描码）
    int 16h
    cmp al,27                  ; 27 是 Esc 键的 ASCII 码
    jne choose_digit           ; 不是 Esc 就继续判断是不是数字键
    jmp quit                   ; 按了 Esc，直接退出游戏

choose_digit:
    cmp al,'1'                 ; 按键字符小于 '1'？
    jb choose_level            ; 无效按键，回去继续等
    cmp al,'3'                 ; 按键字符大于 '3'？
    ja choose_level            ; 无效按键，回去继续等

    mov level,al               ; 记下难度字符（'1'/'2'/'3'），稍后显示在屏幕右上角
    sub al,'0'                 ; 把字符 '1'~'3' 转换成真正的数字 1~3
    xor ah,ah                  ; 清空高字节，此时 AX = 难度数字(1、2 或 3)

    ; --- 根据难度计算移动间隔 pace = 7 - 2 * 难度 ---
    ; 系统时钟每秒约走 18.2 拍（每拍约 55 毫秒）：
    ; 难度 1(Easy) -> pace=5（最慢）；难度 2(Normal) -> pace=3；难度 3(Hard) -> pace=1（最快）
    mov bx,6
    sub bx,ax                  ; bx = 6 - 难度
    sub bx,ax                  ; bx = 6 - 2*难度
    inc bx                     ; bx = 7 - 2*难度
    mov pace,bx                ; 存进速度间隔变量 pace

; =========================== 4. 初始化游戏画面与蛇 ===========================
    ; 重新清屏并隐藏光标，擦掉难度菜单，准备进入游戏画面
    mov ax,0003h
    int 10h
    mov ah,01h
    mov cx,2000h
    int 10h

    ; --- 绘制顶部标题、当前难度、底部按键说明 ---
    mov dx,0113h               ; 第 1 行，第 19 列：写 "S N A K E"
    mov si,OFFSET title_msg
    call write_text
    mov dx,012Dh               ; 第 1 行，第 45 列：写 "Level: "
    mov si,OFFSET level_msg
    call write_text            ; 注意：write_text 返回后，DL 已经自动右移到了冒号空格后面
    mov al,level               ; 取出难度字符 '1'/'2'/'3'
    mov ah,0Eh                 ; 颜色 0Eh = 黑底亮黄色
    call put_cell              ; 紧挨着 "Level: " 显示难度数字
    mov dx,1613h               ; 第 22 行(16h)，第 19 列(13h)：写底部操作提示
    mov si,OFFSET keys_msg
    call write_text

    call border                ; 画出四周青色的 '#' 围墙

    ; --- 重置游戏初始数据（按 R 重开游戏时也能恢复到初始状态）---
    mov heading,1              ; 初始方向：向右
    mov points,0               ; 初始分数：0
    mov length_,4              ; 初始长度：4 节
    mov body[0],0C28h          ; 蛇头：(12行, 40列)
    mov body[2],0C27h          ; 第2节：(12行, 39列)
    mov body[4],0C26h          ; 第3节：(12行, 38列)
    mov body[6],0C25h          ; 蛇尾：(12行, 37列)
    call show_score            ; 在屏幕上显示初始分数 "Score: 0"

    ; --- 把初始的 4 节蛇画到屏幕上 ---
    mov cx,length_             ; 循环次数 = 蛇的长度(4)
    xor si,si                  ; 数组下标 si = 0（指向蛇头）
draw_body:
    mov dx,body[si]            ; 取出这一节的坐标
    mov ax,0A6Fh               ; 默认画成蛇身：0Ah(亮绿色) + 6Fh(字符 'o')
    or si,si                   ; 判断 si 是不是 0（即是不是蛇头）
    jnz draw_segment           ; 如果不是 0，就用绿色 'o'
    mov ax,0E40h               ; 如果是蛇头，改成：0Eh(亮黄色) + 40h(字符 '@')
draw_segment:
    call put_cell              ; 把这一节画到屏幕上
    add si,2                   ; 每节坐标占 2 字节，下标 +2 指向下一节
    loop draw_body             ; CX 减 1，没画完就继续循环

    ; --- 用当前系统时间初始化随机数种子，并生成第一颗食物 ---
    xor ah,ah                  ; BIOS 1Ah 中断 00h 号功能：读取系统时钟计数
    int 1Ah                    ; 返回值的低 16 位在 DX 里，每次运行都不太一样，很适合当随机种子
    mov seed,dx
    call spawn_food            ; 生成并画出第一颗红色食物 '*'

    ; --- 记录游戏开始时的时钟节拍，作为第一帧计时起点 ---
    xor ah,ah
    int 1Ah
    mov last_tick,dx

; =========================== 5. 游戏主循环 ===================================
frame:
    ; 用 DI 暂存“这一帧准备转向的新方向”，先默认等于当前方向 heading
    ; 为什么不直接改 heading？防止玩家在一帧内连按两个键导致原地 180° 掉头撞死自己！
    mov di,heading

poll_key:
    ; --- 非阻塞检查键盘：看看有没有按键，没按就不傻等 ---
    mov ah,01h                 ; BIOS 16h 中断 01h 号功能：查询键盘缓冲区是否有按键
    int 16h
    jz check_time              ; 没按键（ZF=1）就直接去检查时间到了没有
    xor ah,ah                  ; 有按键！用 00h 号功能把按键从缓冲区真正读出来
    int 16h
    cmp al,27                  ; 是 Esc 键吗？
    jne decode
    jmp quit                   ; 按了 Esc，退出游戏
decode:
    call direction             ; 解析方向键 / WASD，如果是合法转向就更新到 DI

check_time:
    ; --- 检查距离上一步是否经过了足够的时间（控制蛇的移动速度）---
    xor ah,ah
    int 1Ah                    ; 读当前系统时钟节拍到 DX
    mov ax,dx
    sub ax,last_tick           ; 算出经过了多少拍（无符号减法可自动处理计时溢出回绕）
    cmp ax,pace                ; 经过的拍数 < 设定的 pace 吗？
    jb poll_key                ; 时间还没到，继续回去监听键盘
    mov last_tick,dx           ; 时间到了！更新 last_tick 为当前时间

    ; --- 正式确定本帧方向，并算出“新蛇头”的坐标 ---
    mov heading,di             ; 把刚才缓存的方向正式生效
    mov dx,body[0]             ; 取出旧蛇头坐标
    add dx,heading             ; 加上方向偏移量 -> DX 现在就是新蛇头的坐标！

    ; --- 碰撞检测 1：有没有撞到四周的墙壁？---
    cmp dl,LEFT_W              ; 列号 <= 左墙？
    jbe hit
    cmp dl,RIGHT_W             ; 列号 >= 右墙？
    jae hit
    cmp dh,TOP_W               ; 行号 <= 上墙？
    jbe hit
    cmp dh,BOTTOM_W            ; 行号 >= 下墙？
    jae hit

    ; --- 碰撞检测 2：有没有撞到自己的身体？---
    mov cx,length_             ; 默认要检查蛇身的全部节数
    cmp dx,food                ; 新蛇头正好吃到食物了吗？
    je test_body               ; 吃到了 -> 蛇尾不会移走，所以整条蛇都要检查
    dec cx                     ; 没吃到 -> 蛇尾这一步马上会挪走，所以最后一节不用查（追尾巴合法）
test_body:
    xor si,si                  ; 从第 0 节开始逐节比对
test_segment:
    cmp dx,body[si]            ; 新蛇头坐标和这一节蛇身重合了吗？
    je hit                     ; 重合了就是撞到自己，判负！
    add si,2                   ; 检查下一节
    loop test_segment
    jmp advance                ; 一路畅通，准备真正移动蛇！

hit:
    jmp lost                   ; 中转跳转：条件跳转距离有限，先跳到这里再长跳转到 lost

; --- 移动蛇身 & 处理吃食物 ---
advance:
    mov bx,length_
    shl bx,1                   ; bx = length_ * 2（算出当前数组末尾的字节偏移）
    mov bp,0                   ; 用 BP 当标记：0 = 没吃到食物，1 = 吃到食物（蛇要变长）
    cmp dx,food                ; 新蛇头坐标 == 食物坐标吗？
    jne drop_tail              ; 没吃到 -> 去擦掉旧蛇尾

    ; 【吃到食物的情况】：蛇长度 +1，标记 bp=1，不擦蛇尾（相当于尾巴多留一节）
    inc length_
    inc bp
    jmp shift_body

drop_tail:
    ; 【没吃到食物的情况】：把最后一节蛇尾从屏幕上擦掉（画成空格）
    sub bx,2                   ; bx 指向当前蛇尾在 body 数组中的位置
    push dx                    ; 先把“新蛇头坐标”压栈保护起来
    mov dx,body[bx]            ; 取出旧蛇尾坐标
    mov ax,0720h               ; 07h(灰白字黑底) + 20h(空格字符 ' ') -> 擦除该格子
    call put_cell
    pop dx                     ; 恢复“新蛇头坐标”

shift_body:
    ; --- 把数组里的蛇身坐标整体往后挪一格（从尾巴往头方向挪，防止覆盖数据）---
    ; 比如原来 [头, 节1, 节2, 尾]，挪完后 [旧头] 会跑到 body[2]，空出 body[0] 给新蛇头
    mov ax,body[bx-2]          ; 取前一节的坐标
    mov body[bx],ax            ; 放到当前位置
    sub bx,2                   ; 往前退一节
    jnz shift_body             ; 直到 bx 减到 0 为止

    ; --- 更新画面上的蛇头与脖子 ---
    push dx                    ; 保护新蛇头坐标
    mov dx,body[2]             ; body[2] 现在是“原来的蛇头”位置
    mov ax,0A6Fh               ; 把旧蛇头 '@' 改画成绿色的身体 'o'
    call put_cell
    pop dx                     ; 恢复新蛇头坐标

    mov body[0],dx             ; 把新蛇头坐标写进数组第 0 位
    mov ax,0E40h               ; 在新位置画上黄色的蛇头 '@'
    call put_cell

    ; --- 判断刚才有没有吃到食物 ---
    or bp,bp                   ; BP 是 0 吗？
    jz next_frame              ; 没吃到食物，直接进入下一帧

    ; 【吃到食物后的结算】：加分、刷新分数显示、判断是否通关
    inc points                 ; 分数 +1
    call show_score            ; 刷新屏幕上的分数
    cmp length_,CAPACITY       ; 蛇的长度已经占满整个棋盘（640格）了吗？
    jne more_food              ; 还没满，去生成下一颗食物
    jmp won                    ; 占满全屏，玩家大获全胜！
more_food:
    call spawn_food            ; 在空位上刷一颗新食物
next_frame:
    jmp frame                  ; 回到主循环开始下一帧

; =========================== 6. 胜负结算与退出 ===============================
won:
    mov si,OFFSET win_msg      ; 通关提示文字
    jmp result
lost:
    mov si,OFFSET end_msg      ; 撞墙/撞自己失败提示文字
result:
    mov dx,0B15h               ; 在屏幕中央（第 11 行，第 21 列）显示结算文字
    call write_text

result_key:
    ; 等待玩家选择：按 R 重来，按 Esc 退出
    xor ah,ah
    int 16h                    ; 阻塞等待按键
    cmp al,27                  ; 按了 Esc？
    je quit
    or al,20h                  ; 小技巧：把大写字母转小写（'R'->'r'，'r' 还是 'r'）
    cmp al,'r'                 ; 按了 R 或 r？
    jne result_key             ; 按了其他键，忽略并继续等
    jmp reset_screen           ; 跳回开头，重新选难度再来一局！

quit:
    mov ax,0003h               ; 清屏并恢复正常光标显示
    int 10h
    mov ax,4C00h               ; DOS 21h 中断 4Ch 号功能：正常结束程序，返回操作系统
    int 21h

; =========================== 7. 子程序区 =====================================

; -----------------------------------------------------------------------------
; 子程序：put_cell（画一个字符到屏幕指定格子）
; 输入：AX（AH=颜色属性, AL=字符ASCII码），DX（DH=行号 0~24, DL=列号 0~79）
; 说明：直接写入显存 B800h，并在内部保护 BX、DI、AX，不破坏调用者的寄存器
; -----------------------------------------------------------------------------
put_cell PROC NEAR
    push bx
    push di
    push ax                    ; 先存住要写的颜色和字符，因为下面乘法要用 AX

    ; 显存偏移量公式：offset = (行号 * 80 + 列号) * 2
    ; （一行有 80 个字符，每个字符在显存里占 2 个字节）
    mov al,dh                  ; AL = 行号
    mov bl,80                  ; 每行 80 列
    mul bl                     ; AX = 行号 * 80
    xor bh,bh
    mov bl,dl                  ; BX = 列号
    add ax,bx                  ; AX = 行号 * 80 + 列号
    shl ax,1                   ; 左移 1 位相当于 *2，算出显存字节偏移
    mov di,ax                  ; 存入变址寄存器 DI

    pop ax                     ; 取回刚才保存的颜色和字符
    mov es:[di],ax             ; 直接写进显存！屏幕立刻显示该字符

    pop di
    pop bx
    ret
put_cell ENDP

; -----------------------------------------------------------------------------
; 子程序：border（画出围墙矩形边框）
; -----------------------------------------------------------------------------
border PROC NEAR
    mov dl,LEFT_W              ; 从最左列开始画上下两条横墙
    mov ax,0B23h               ; 0Bh(亮青色) + 23h(字符 '#')
border_h:
    mov dh,TOP_W               ; 画上墙对应一格
    call put_cell
    mov dh,BOTTOM_W            ; 画下墙对应一格
    call put_cell
    inc dl                     ; 往右移一列
    cmp dl,RIGHT_W             ; 画到最右列了吗？
    jbe border_h               ; 没到（<= RIGHT_W）就继续

    mov dh,TOP_W+1             ; 接着画左右两条竖墙（四个角已经画过，从 TOP_W+1 开始）
border_v:
    mov dl,LEFT_W              ; 画左墙对应一格
    call put_cell
    mov dl,RIGHT_W             ; 画右墙对应一格
    call put_cell
    inc dh                     ; 往下移一行
    cmp dh,BOTTOM_W            ; 到下墙之前一行结束（< BOTTOM_W）
    jb border_v
    ret
border ENDP

; -----------------------------------------------------------------------------
; 子程序：direction（解析按键并尝试改变方向）
; 输入：AX = int 16h 读到的按键（AH=扫描码，AL=ASCII码），DI = 当前暂存方向
; 输出：如果按键合法且不是当前移动方向的 180° 反向，则更新 DI
; -----------------------------------------------------------------------------
direction PROC NEAR
    or al,20h                  ; 把大写字母转小写（支持大/小写 WASD）
    cmp ah,48h                 ; 方向键 ↑ 的扫描码是 48h
    je key_up
    cmp al,'w'                 ; 或者是 W 键
    je key_up
    cmp ah,50h                 ; 方向键 ↓ 的扫描码是 50h
    je key_down
    cmp al,'s'                 ; 或者是 S 键
    je key_down
    cmp ah,4Bh                 ; 方向键 ← 的扫描码是 4Bh
    je key_left
    cmp al,'a'                 ; 或者是 A 键
    je key_left
    cmp ah,4Dh                 ; 方向键 → 的扫描码是 4Dh
    je key_right
    cmp al,'d'                 ; 或者是 D 键
    je key_right
    ret                        ; 按了其他无关按键，什么也不做直接返回

key_up:
    mov bx,0FF00h              ; 向上：行号 -1（DH + FFh 等价于 DH - 1）
    jmp apply_dir
key_down:
    mov bx,0100h               ; 向下：行号 +1（DH + 1）
    jmp apply_dir
key_left:
    mov bx,0FFFFh              ; 向左：列号 -1（DX + FFFFh 等价于 DL - 1）
    jmp apply_dir
key_right:
    mov bx,1                   ; 向右：列号 +1（DL + 1）
    jmp apply_dir

apply_dir:
    ; --- 防掉头检测：禁止直接 180° 反向 ---
    ; 妙处：右(0001h)取负是左(0FFFFh)，下(0100h)取负是上(0FF00h)！
    mov ax,heading             ; 取出上一帧实际走的方向
    neg ax                     ; 求它的反方向
    cmp ax,bx                  ; 玩家想转的新方向刚好是反方向吗？
    je dir_done                ; 是反方向 -> 忽略这次按键，不让蛇撞死自己
    mov di,bx                  ; 合法转向 -> 暂存到 DI，等这一帧时间到了再执行
dir_done:
    ret
direction ENDP

; -----------------------------------------------------------------------------
; 子程序：spawn_food（在围墙内的空位上随机生成一颗食物）
; 思路：先用经典伪随机公式算出一个起点格子；如果刚好落在蛇身上，就顺着格子
;       一格一格往后找，直到找到空位（调用前已确保棋盘没满，所以必能找到）。
; -----------------------------------------------------------------------------
spawn_food PROC NEAR
    ; --- 1. 线性同余法生成伪随机数：seed = (seed * 25173 + 13849) mod 65536 ---
    mov ax,seed
    mov bx,25173
    mul bx                     ; 16位乘法，低 16 位留在 AX 里（自动对 65536 取模）
    add ax,13849
    mov seed,ax                ; 更新种子，供下次使用

    ; --- 2. 把随机数映射到棋盘内的格子编号（0 ~ 639）---
    xor dx,dx                  ; 32位除法前清零高 16 位 DX
    mov bx,CAPACITY            ; 除以总格子数 640
    div bx                     ; 余数 DX 就是 0 ~ 639 之间的随机编号

    ; --- 3. 把一维编号拆成二维的 (行, 列) 坐标 ---
    mov ax,dx                  ; AX = 0 ~ 639
    mov bl,RIGHT_W-LEFT_W-1    ; BL = 棋盘内部宽度（40 列）
    div bl                     ; 商 AL = 相对行号(0~15)，余数 AH = 相对列号(0~39)
    mov dh,al                  ; DH = 相对行
    mov dl,ah                  ; DL = 相对列
    add dh,TOP_W+1             ; 加上上墙偏移，变成真实的屏幕行号（4~19）
    add dl,LEFT_W+1            ; 加上左墙偏移，变成真实的屏幕列号（20~59）

food_test:
    ; --- 4. 检查这个格子是不是被蛇身占用了 ---
    xor si,si
    mov cx,length_             ; 遍历蛇的每一节
food_scan:
    cmp dx,body[si]            ; 和蛇身重合了吗？
    je food_next               ; 重合了！换下一个格子再试
    add si,2
    loop food_scan

    ; --- 5. 找到空位！保存食物坐标并在屏幕上画出红色 '*' ---
    mov food,dx
    mov ax,0C2Ah               ; 0Ch(亮红色) + 2Ah(字符 '*')
    call put_cell
    ret

food_next:
    ; --- 6. 顺着棋盘往右找下一格，到行尾换行，到底部回到左上角 ---
    inc dl                     ; 往右移 1 列
    cmp dl,RIGHT_W             ; 还没撞到右墙？
    jb food_test               ; 没撞墙就直接测这个新格子
    mov dl,LEFT_W+1            ; 撞右墙了：列号回到最左边
    inc dh                     ; 行号 +1（换到下一行）
    cmp dh,BOTTOM_W            ; 还没撞到下墙？
    jb food_test
    mov dh,TOP_W+1             ; 撞下墙了：绕回到最顶上一行，继续找
    jmp food_test
spawn_food ENDP

; -----------------------------------------------------------------------------
; 子程序：write_text（在屏幕上显示一串以 0 结尾的白色文字）
; 输入：DS:SI = 字符串首地址，DX = 起始位置(DH=行, DL=列)
; 输出：返回时 DL 会停在字符串最后一个字符的右侧一格
; -----------------------------------------------------------------------------
write_text PROC NEAR
text_char:
    mov al,[si]                ; 取出当前字符
    inc si                     ; 指针移向下一个字符
    or al,al                   ; 判断是不是结束符 0
    jz text_done               ; 是 0 就说明打印完毕，返回
    mov ah,0Fh                 ; 0Fh = 黑底亮白色
    call put_cell              ; 把这个字符画出来
    inc dl                     ; 列号 +1，准备画下一个字符
    jmp text_char
text_done:
    ret
write_text ENDP

; -----------------------------------------------------------------------------
; 子程序：show_score（在左上方显示 "Score: 数字"）
; 思路：内存里的 points 是二进制数，通过不断“除以 10 取余”拆出每一位数字；
;       先算出来的是个位，所以先压栈，全部算完再出栈，就能按从高到低顺序打印。
; -----------------------------------------------------------------------------
show_score PROC NEAR
    mov dx,0213h               ; 第 2 行，第 19 列：先打印 "Score: "
    mov si,OFFSET score_msg
    call write_text
    mov di,dx                  ; 记下 "Score: " 后面紧接着的坐标位置（稍后在这里写数字）

    mov ax,points              ; AX = 当前得分
    xor cx,cx                  ; CX 用来统计这个分数一共有几位数
    mov bx,10                  ; 除数 = 10（用来转十进制）
score_digit:
    xor dx,dx                  ; 除法前清零 DX
    div bx                     ; AX / 10 -> 商在 AX，余数(最低位数字 0~9)在 DX
    push dx                    ; 把这一位数字压进栈里（倒序存，等下就能正序取）
    inc cx                     ; 位数计数器 +1
    or ax,ax                   ; 商变成 0 了吗？（就算分数是 0，也会至少执行一次压入 0）
    jnz score_digit            ; 商不为 0，继续拆下一位

    mov dx,di                  ; 恢复坐标到 "Score: " 后面
score_print:
    pop ax                     ; 从栈里弹出最高位数字（0~9）
    add al,'0'                 ; 加上 '0' 的 ASCII 码，把数字 0~9 变成字符 '0'~'9'
    mov ah,0Eh                 ; 0Eh = 黑底亮黄色
    call put_cell              ; 显示这一位数字
    inc dl                     ; 列号 +1，向右移动一格
    loop score_print           ; 打印完所有位数
    ret
show_score ENDP

GAME ENDS

; 指定程序从 start: 标号处开始执行
END start
