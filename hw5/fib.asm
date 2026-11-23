; ============================================================
; 作业5：递归调用
; 求斐波那契数列第 n 项：
;     F(0)=0, F(1)=1, F(n)=F(n-1)+F(n-2)
; 从键盘输入 n（1≤n≤100），输出 F(n)。
;
; 实现要点：
;   1. 递归公式不变，但采用【记忆化】避免指数级的重复计算：
;      朴素递归在 n=100 时需要约 1.15×10^21 次调用（不可能算完）；
;      记忆化后每个 F(k) 只计算一次，总共约 2n-1 次调用。
;   2. F(100)=354224848179261915075，二进制共 69 位，
;      16 位寄存器装不下，所以用 5 个字（80 位）表示一个数，
;      加法时从低字到高字用 ADC 带进位逐字相加。
;   3. PRINT_BIG：80 位的二进制数反复除以 10，余数压栈，
;      最后按相反顺序输出，即可得到十进制结果。
; ============================================================
DATA SEGMENT
    MSG_IN   DB 'Please input n (1-100): $'
    MSG_F1   DB 'F(', '$'
    MSG_F2   DB ') = $'
    MSG_ERR  DB 'Input error! n must be in 1..100.', 0DH, 0AH, '$'
    CRLF     DB 0DH, 0AH, '$'
    BUF      DB 10, 0, 10 DUP(0) ; 键盘缓冲：最大 10 个字符、实际长度、字符内容
    NVAL     DW 0                ; 保存输入的 n
    VALID    DB 101 DUP(0)       ; VALID[k]≠0 表示 MEMO[k] 已经算好
    MEMO     DW 505 DUP(0)       ; 101 项 × 5 字 = F(0)..F(100)，每项 80 位
    NUMTMP   DW 5 DUP(0)         ; 输出时使用的临时数（不破坏 MEMO）
DATA ENDS

; ------------------------------------------------------------
; 栈空间：每个递归活动记录占 14 字节（见文档），
; FIB(n) 先递归到 F(1)，最大活动层数为 n=100 层，
; 共 100×14=1400 字节；加上 DOS 中断调用等的少量开销，
; 2KB 足够，不会发生 Stack Overflow。
; ------------------------------------------------------------
STACK SEGMENT STACK
    DW 400H DUP(?)               ; 400H 个字 = 2048 字节
STACK ENDS

CODE SEGMENT
    ASSUME CS:CODE, DS:DATA, SS:STACK

START:
    MOV AX, DATA
    MOV DS, AX

INPUT_N:
    LEA DX, MSG_IN
    MOV AH, 09H
    INT 21H                      ; 输出提示信息
    LEA DX, BUF
    MOV AH, 0AH
    INT 21H                      ; 从键盘输入字符串（最多 10 个字符）
    LEA DX, CRLF
    MOV AH, 09H
    INT 21H                      ; 换行

    ; ---- 把输入的十进制字符串转换为数值，结果放入 BX ----
    MOV CL, [BUF+1]              ; CL = 实际输入的字符数
    XOR CH, CH
    JCXZ INPUT_ERROR             ; 空输入
    LEA SI, BUF+2                ; SI 指向第一个字符
    XOR BX, BX                   ; BX = 转换结果

PARSE:
    MOV AL, [SI]
    CMP AL, '0'
    JB INPUT_ERROR               ; 不是数字字符
    CMP AL, '9'
    JA INPUT_ERROR
    SUB AL, '0'                  ; 数字字符 -> 数值
    XOR AH, AH
    MOV DI, AX                   ; DI = 当前位的值

    MOV AX, BX
    MOV DX, 10
    MUL DX                       ; DX:AX = BX × 10
    TEST DX, DX
    JNZ INPUT_ERROR              ; 乘 10 后超出 16 位，说明输入太大
    MOV BX, AX
    ADD BX, DI                   ; BX = BX×10 + 当前位
    CMP BX, 100
    JA INPUT_ERROR               ; 已经超过 100，不必再解析（也避免溢出）
    INC SI
    LOOP PARSE

    CMP BX, 1
    JB INPUT_ERROR               ; n < 1
    CMP BX, 100
    JA INPUT_ERROR               ; n > 100

    ; ---- 调用递归子程序，计算 F(n) ----
    MOV [NVAL], BX               ; 保存 n
    MOV AX, BX                   ; 入口参数：AX = n
    CALL FIB

    ; ---- 输出：F(n) = 结果 ----
    LEA DX, MSG_F1
    MOV AH, 09H
    INT 21H                      ; 输出 "F("
    MOV AX, [NVAL]
    CALL PRINT_DEC               ; 输出 n
    LEA DX, MSG_F2
    MOV AH, 09H
    INT 21H                      ; 输出 ") = "

    MOV AX, [NVAL]               ; 计算 MEMO[n] 的地址：n × 10 字节
    MOV CX, 10
    MUL CX
    MOV SI, AX
    MOV BX, OFFSET MEMO
    ADD SI, BX                   ; SI = &MEMO[n]
    CALL PRINT_BIG               ; 输出 80 位的 F(n)

    LEA DX, CRLF
    MOV AH, 09H
    INT 21H                      ; 换行

    MOV AX, 4C00H
    INT 21H                      ; 返回 DOS

INPUT_ERROR:
    LEA DX, MSG_ERR
    MOV AH, 09H
    INT 21H                      ; 输出错误提示
    MOV AX, 4C01H
    INT 21H                      ; 输入非法，带错误码返回 DOS

; ============================================================
; 子程序 FIB：递归计算 F(n)，结果存入 MEMO[n]
;   入口：AX = n（0～100）
;   说明：递归公式 F(n)=F(n-1)+F(n-2)；
;         VALID[n]=1 时直接返回（记忆化），避免重复计算。
;
;   每个活动记录（栈帧）占 14 字节：
;       [BP+2]  返回地址          2 字节
;       [BP+0]  调用者的 BP       2 字节
;       [BP-2]  n                 2 字节
;       [BP-4]  调用者的 BX       2 字节
;       [BP-6]  调用者的 CX       2 字节
;       [BP-8]  调用者的 SI       2 字节
;       [BP-10] 调用者的 DI       2 字节
; ============================================================
FIB PROC
    PUSH BP
    MOV  BP, SP                  ; 建立栈帧
    PUSH AX                      ; [BP-2] = n（保存入口参数）
    PUSH BX                      ; 保存要使用的寄存器
    PUSH CX
    PUSH SI
    PUSH DI

    MOV  BX, AX                  ; BX = n
    CMP  BX, 1
    JA   FIB_CHECK               ; n > 1，转去检查是否已经计算过

    ; ---- 递归出口：F(0)=0，F(1)=1 ----
    MOV  AX, BX
    MOV  CX, 10
    MUL  CX                      ; DX:AX = n×10（n≤1，DX=0）
    MOV  DI, AX                  ; DI = n×10
    MOV  SI, OFFSET MEMO
    ADD  SI, DI                  ; SI = &MEMO[n]
    MOV  WORD PTR [SI], BX       ; 低字 = n
    MOV  WORD PTR [SI+2], 0      ; 高 4 个字清零
    MOV  WORD PTR [SI+4], 0
    MOV  WORD PTR [SI+6], 0
    MOV  WORD PTR [SI+8], 0
    JMP  FIB_SET_VALID

FIB_CHECK:
    MOV  SI, OFFSET VALID
    MOV  AL, [SI+BX]             ; AL = VALID[n]
    TEST AL, AL
    JNZ  FIB_DONE                ; 已计算过，直接返回

    ; ---- 递归调用：先算 F(n-1)，再算 F(n-2) ----
    MOV  AX, BX
    DEC  AX
    CALL FIB                     ; FIB(n-1)
    MOV  AX, BX
    SUB  AX, 2
    CALL FIB                     ; FIB(n-2)（已算过，会立即返回）

    ; ---- MEMO[n] = MEMO[n-1] + MEMO[n-2]，80 位加法 ----
    MOV  AX, BX
    MOV  CX, 10
    MUL  CX                      ; DX:AX = n×10
    MOV  DI, AX
    MOV  SI, OFFSET MEMO
    ADD  DI, SI                  ; DI = &MEMO[n]
    MOV  SI, DI
    SUB  SI, 10                  ; SI = &MEMO[n-1]
    MOV  BX, DI
    SUB  BX, 20                  ; BX = &MEMO[n-2]
    MOV  CX, 5                   ; 5 个字，从低到高相加
    CLC                          ; 最低字相加前清进位
FIB_ADD:
    MOV  AX, [SI]
    ADC  AX, [BX]                ; 带进位相加
    MOV  [DI], AX
    LEA  SI, [SI+2]              ; 注意：指针只能用 LEA/INC 后移，
    LEA  BX, [BX+2]              ; ADD 会改写进位标志 CF，
    LEA  DI, [DI+2]              ; 从而破坏多字加法的进位链
    LOOP FIB_ADD

FIB_SET_VALID:
    MOV  AL, [BP-2]              ; AL = n
    XOR  AH, AH
    MOV  SI, OFFSET VALID
    ADD  SI, AX
    MOV  BYTE PTR [SI], 1        ; VALID[n] = 1

FIB_DONE:
    POP  DI                      ; 恢复寄存器，栈帧出栈
    POP  SI
    POP  CX
    POP  BX
    POP  AX
    POP  BP
    RET                          ; 返回到调用处
FIB ENDP

; ------------------------------------------------------------
; 子程序 PRINT_DEC
;   入口：AX = 无符号整数（0～65535）
;   功能：按十进制输出
;   说明：反复除以 10，余数压栈，最后逆序输出
; ------------------------------------------------------------
PRINT_DEC PROC
    MOV  CX, 0                   ; CX = 十进制位数
    MOV  BX, 10
DEC_DIV:
    XOR  DX, DX
    DIV  BX                      ; AX = 商，DX = 余数
    PUSH DX
    INC  CX
    CMP  AX, 0
    JNE  DEC_DIV
DEC_OUT:
    POP  DX
    ADD  DL, '0'
    MOV  AH, 02H
    INT  21H                     ; 逐位输出
    LOOP DEC_OUT
    RET
PRINT_DEC ENDP

; ------------------------------------------------------------
; 子程序 PRINT_BIG
;   入口：SI = 指向 5 个字（80 位）的二进制数
;   功能：按十进制输出该数
;   说明：把数复制到 NUMTMP，反复“整体除以 10”，
;         每次的余数就是最低十进制位，压栈保存；
;         除到 0 后，再逆序出栈输出。
; ------------------------------------------------------------
PRINT_BIG PROC
    PUSH BP
    MOV  BP, SP
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    ; ---- 复制到自己的临时缓冲区 NUMTMP ----
    MOV  DI, OFFSET NUMTMP
    MOV  CX, 5
COPY_NUM:
    MOV  AX, [SI]
    MOV  [DI], AX
    ADD  SI, 2
    ADD  DI, 2
    LOOP COPY_NUM

    MOV  DI, 0                   ; DI = 十进制位数
DIV10_LOOP:
    XOR  DX, DX                  ; 高字除之前，余数清 0
    MOV  BX, 10
    MOV  SI, OFFSET NUMTMP+8     ; 从最高字开始除
    MOV  CX, 5
DIV_WORD:
    MOV  AX, [SI]
    DIV  BX                      ; DX:AX / 10；AX=商，DX=余数
    MOV  [SI], AX                ; 商写回
    SUB  SI, 2
    LOOP DIV_WORD
    PUSH DX                      ; 余数（当前最低十进制位）压栈
    INC  DI

    ; ---- 判断 NUMTMP 是否已经变成 0 ----
    MOV  AX, NUMTMP
    OR   AX, NUMTMP+2
    OR   AX, NUMTMP+4
    OR   AX, NUMTMP+6
    OR   AX, NUMTMP+8
    JNZ  DIV10_LOOP              ; 不为 0，继续除

    MOV  CX, DI                  ; CX = 位数
OUT_DIGIT:
    POP  DX
    ADD  DL, '0'
    MOV  AH, 02H
    INT  21H                     ; 逆序输出各位数字
    LOOP OUT_DIGIT

    POP  DI
    POP  SI
    POP  DX
    POP  CX
    POP  BX
    POP  BP
    RET
PRINT_BIG ENDP

CODE ENDS
END START
