# 作业 5：递归调用——斐波那契数列

> 题目：求斐波那契数列 `F(n) = F(n-1) + F(n-2)`，且 `F(0)=0`、`F(1)=1`。
> 从键盘输入 `n`（1 ≤ n ≤ 100），用递归实现，输出第 n 个斐波那契数。
> 要求使用寄存器、初始化栈空间并分析栈大小，单步跟踪栈的变化，并用 C 语言实现后查看反汇编。

## 1. 文件说明

| 文件 | 说明 |
| --- | --- |
| `fib.asm` | 16 位 DOS 汇编主程序（MASM 语法），递归 + 记忆化 + 80 位整数 |
| `fib.c` | 与汇编算法对应的 C 语言实现（128 位整数），用于反汇编对照 |
| `fib_c.exe` | `fib.c` 用 MinGW GCC 编译出的可执行文件 |
| `FIB.EXE` / `FIB.OBJ` | `fib.asm` 经 MASM 5.0 / LINK 3.6 汇编链接后的结果 |
| `hw5.md` | 本说明文档 |

### 要求与实现对照

| 题目要求 | 实现位置 |
| --- | --- |
| 1. 键盘输入 n（1≤n≤100） | `fib.asm` 的输入解析与校验；非法输入直接报错 |
| 2. 输出第 n 个斐波那契数 | `FIB` 计算 + `PRINT_BIG` 输出 80 位十进制 |
| 3. 用递归实现 | `FIB` 过程 `CALL FIB` 递归，公式不变 |
| 4. 使用寄存器 | n、数组指针、循环、进位、乘除都在 AX/BX/CX/DX/SI/DI 中完成 |
| 5. 初始化栈空间并分析大小 | `STACK` 段 2KB；第 4 节计算最大 1400 字节 |
| 6. 单步跟踪栈的变化 | 第 5 节给出 n=5 的完整调用/返回 SP 记录与 DEBUG 复现步骤 |
| 7. C 实现并加注释反汇编 | `fib.c`；第 7 节完整反汇编逐行注释 |

## 2. 算法设计

### 2.1 递归定义

```
F(0) = 0
F(1) = 1
F(n) = F(n-1) + F(n-2)      (n ≥ 2)
```

### 2.2 为什么必须做“记忆化”

如果直接按定义写朴素递归：

```
fib(n):
    if n <= 1: return n
    return fib(n-1) + fib(n-2)
```

则计算 `F(n)` 的调用次数 `T(n)` 满足 `T(n) = T(n-1) + T(n-2) + 1`，
可以证明 `T(n) = 2·F(n+1) - 1`。当 `n = 100` 时：

```
T(100) = 2 × F(101) - 1
       ≈ 1.15 × 10^21 次调用
```

即使每秒执行 10 亿次调用，也需要约 **3.6 万年**，所以朴素递归在 n=100 时实际上不可行。

本程序仍然使用题目要求的递归公式，但增加一张记忆表：

- `VALID[k] ≠ 0` 表示 `F(k)` 已经计算过；
- `MEMO[k]` 存放 `F(k)` 的值；
- 计算 `F(n)` 时，若 `VALID[n]` 已置位就直接返回；
- 否则递归计算 `F(n-1)` 和 `F(n-2)`，再把两者相加存入 `MEMO[n]`。

这样每个 `F(k)` 只真正计算一次，总调用次数约为 `2n-1` 次（n=100 时为 199 次），
而递归深度和递归公式都保持不变。

### 2.3 数值范围：为什么用 80 位整数

| 范围 | 能表示的最大 n | 说明 |
| --- | --- | --- |
| 16 位无符号 | n = 24 | `F(24)=46368`，`F(25)=75025 > 65535` |
| 32 位无符号 | n = 47 | `F(47)=2971215073`，`F(48)=4807526976 > 2^32` |
| 64 位无符号 | n = 93 | `F(94)=19740274219868223167 > 2^64` |
| **80 位（本程序）** | **n = 100（题目上限）** | `F(100)=354224848179261915075`，只有 69 位二进制 |

所以仅用 16 位寄存器（AX/BX 等）不能直接存结果，本程序把每个数表示为
**5 个字（5 × 16 = 80 位）**，按小端顺序存放：低字在前，高字在后。

数组定义：

```asm
VALID    DB 101 DUP(0)       ; 101 个标志
MEMO     DW 505 DUP(0)       ; 101 项 × 5 字，每项 80 位
```

例如 `F(100)` 在 `MEMO[100]` 中占 10 个字节，加法时用 `ADC` 从低字到高字
逐字相加并传递进位：

```asm
    CLC
FIB_ADD:
    MOV  AX, [SI]
    ADC  AX, [BX]       ; 带进位相加
    MOV  [DI], AX
    LEA  SI, [SI+2]     ; 注意：用 LEA 而不是 ADD！
    LEA  BX, [BX+2]     ; ADD 会改写 CF，破坏多字加法的进位链
    LEA  DI, [DI+2]
    LOOP FIB_ADD
```

### 2.4 输出：80 位数转十进制

`PRINT_BIG` 把 80 位数复制到临时缓冲区 `NUMTMP`，然后反复执行“整个数除以 10”：

1. 从最高字到最低字依次做 `DIV 10`，高字除法的余数留给低字继续除；
2. 最后得到的余数就是当前最低十进制位，压栈保存；
3. 商不为 0 就继续除；
4. 除完后按相反顺序出栈并输出数字字符。

例如 `F(100)` 会循环 21 次，得到 21 位十进制数。

## 3. 程序结构与寄存器使用

### 3.1 总体流程

```
main:
    初始化 DS
    提示并读入 n（INT 21H AH=0AH）
    把十进制字符串转换成数值，校验 1 ≤ n ≤ 100
    CALL FIB(n)
    输出 "F(n) = " 和 MEMO[n]
    返回 DOS

FIB(n):
    保存 BP 和用到的寄存器，建立栈帧
    if n ≤ 1: MEMO[n] = n, VALID[n] = 1, 返回
    if VALID[n]: 直接返回
    CALL FIB(n-1)
    CALL FIB(n-2)
    MEMO[n] = MEMO[n-1] + MEMO[n-2]   （5 字 ADC 加法）
    VALID[n] = 1
    恢复寄存器，返回
```

### 3.2 寄存器分工

| 寄存器 | 用途 |
| --- | --- |
| `AX` | FIB 入口参数 n；乘除法被乘数/被除数/商；字符输出 |
| `BX` | FIB 中的 n；数组下标/指针；`DIV 10` 的除数 |
| `CX` | 循环次数（`LOOP`）；乘 10 的乘数 |
| `DX` | `MUL`/`DIV` 的高 16 位或余数 |
| `SI` / `DI` | 数组地址、源/目的指针 |
| `BP` | 栈帧基址，用 `[BP-2]` 取本层的 n |
| `SP` | 栈顶指针（由 PUSH/POP/CALL/RET 自动维护） |
| `DS` | 数据段（MEMO、VALID、字符串） |
| `SS` | 栈段 |

FIB 的入口参数通过 **AX** 传递，递归过程中的 n 保存在 **BX** 和栈帧 `[BP-2]` 中，
数组地址、加法进位、乘法结果都在寄存器中完成，满足“过程中要求使用寄存器”的要求。

### 3.3 FIB 的核心代码

```asm
FIB PROC
    PUSH BP
    MOV  BP, SP                  ; 建立栈帧
    PUSH AX                      ; [BP-2] = n
    PUSH BX
    PUSH CX
    PUSH SI
    PUSH DI

    MOV  BX, AX                  ; BX = n
    CMP  BX, 1
    JA   FIB_CHECK               ; n > 1，检查是否已经算过

    ; ---- 递归出口：F(0)=0, F(1)=1 ----
    MOV  AX, BX
    MOV  CX, 10
    MUL  CX                      ; n×10 字节
    MOV  DI, AX
    MOV  SI, OFFSET MEMO
    ADD  SI, DI
    MOV  WORD PTR [SI], BX       ; MEMO[n] 低字 = n
    MOV  WORD PTR [SI+2], 0
    MOV  WORD PTR [SI+4], 0
    MOV  WORD PTR [SI+6], 0
    MOV  WORD PTR [SI+8], 0
    JMP  FIB_SET_VALID

FIB_CHECK:
    MOV  SI, OFFSET VALID
    MOV  AL, [SI+BX]             ; AL = VALID[n]
    TEST AL, AL
    JNZ  FIB_DONE                ; 已算过，直接返回

    ; ---- 递归 ----
    MOV  AX, BX
    DEC  AX
    CALL FIB                     ; FIB(n-1)
    MOV  AX, BX
    SUB  AX, 2
    CALL FIB                     ; FIB(n-2)

    ; ---- MEMO[n] = MEMO[n-1] + MEMO[n-2] ----
    MOV  AX, BX
    MOV  CX, 10
    MUL  CX                      ; n×10
    MOV  DI, AX
    MOV  SI, OFFSET MEMO
    ADD  DI, SI                  ; DI = &MEMO[n]
    MOV  SI, DI
    SUB  SI, 10                  ; SI = &MEMO[n-1]
    MOV  BX, DI
    SUB  BX, 20                  ; BX = &MEMO[n-2]
    MOV  CX, 5
    CLC
FIB_ADD:
    MOV  AX, [SI]
    ADC  AX, [BX]
    MOV  [DI], AX
    LEA  SI, [SI+2]
    LEA  BX, [BX+2]
    LEA  DI, [DI+2]
    LOOP FIB_ADD

FIB_SET_VALID:
    MOV  AL, [BP-2]
    XOR  AH, AH
    MOV  SI, OFFSET VALID
    ADD  SI, AX
    MOV  BYTE PTR [SI], 1        ; VALID[n] = 1

FIB_DONE:
    POP  DI
    POP  SI
    POP  CX
    POP  BX
    POP  AX
    POP  BP
    RET
FIB ENDP
```

> 易错点：多字加法用 `ADC` 串联进位时，两条 `ADC` 之间不能执行会改写 CF 的指令。
> 这里指针后移必须用 `LEA`（或两条 `INC`，`INC` 不改 CF），不能写成 `ADD SI,2`，
> 否则第一阶段调试时会出现 `F(25) = 9489`（只剩低 16 位）的错误。

## 4. 栈空间分析与初始化

### 4.1 栈段定义

```asm
STACK SEGMENT STACK
    DW 400H DUP(?)       ; 400H 个字 = 1024 个字 = 2048 字节
STACK ENDS
```

`STACK SEGMENT STACK` 让 DOS 在加载程序时自动把 `SS:SP` 指向栈段顶部。
在本程序的跟踪环境中，栈大小为 2048 字节，程序刚进入时 `SP = 0800H`；
执行 `main` 中的 `CALL FIB` 后，`SP = 07FEH`（压入了 2 字节返回地址）。

### 4.2 每个递归栈帧的布局

FIB 每进入一层依次执行：

```
PUSH BP                    ; 2 字节
MOV  BP, SP
PUSH AX                    ; 2 字节   [BP-2] = n
PUSH BX                    ; 2 字节   [BP-4]
PUSH CX                    ; 2 字节   [BP-6]
PUSH SI                    ; 2 字节   [BP-8]
PUSH DI                    ; 2 字节   [BP-10]
```

一共保存 12 字节，再加上 `CALL` 压入的 2 字节返回地址，所以：

```
每个活动记录（栈帧）= 2 + 12 = 14 字节
```

栈帧布局（地址从高到低）：

```
        高地址
        ┌──────────────────┐
 [BP+2] │ 返回地址     2B  │  ← 刚进入 FIB 时 SP 指向这里（记为 E）
 [BP+0] │ 调用者的 BP  2B  │  ← PUSH BP 后 BP 指向这里
 [BP-2] │ n            2B  │  ← PUSH AX
 [BP-4] │ 调用者的 BX  2B  │
 [BP-6] │ 调用者的 CX  2B  │
 [BP-8] │ 调用者的 SI  2B  │
 [BP-10]│ 调用者的 DI  2B  │  ← 全部压栈后 SP = E - 12
        └──────────────────┘
        低地址
```

### 4.3 最大深度和栈大小计算

FIB(n) 先递归调用 FIB(n-1)，一直递归到 F(1) 这个出口，然后再逐层返回。
对于 n=100：

- 最深的活动层数为 **100 层**（FIB(100)、FIB(99)、……、FIB(1)）；
  F(n-2) 调用时已经命中记忆表，只会短暂进入并立即返回，不会继续加深。
- 每层 14 字节，所以最大栈需求：

```
100 × 14 = 1400 字节
```

- 上面的 14 字节已经包含每层的返回地址（包括 main 中 `CALL FIB` 压入的那一个）；
  此外还有 DOS 中断调用、`PRINT_BIG` 压入的十进制数字（最多 21 个字 = 42 字节）
  等少量开销。

因此：

- 如果只开 1KB（1024 字节）栈，1400 字节已经超过，递归到深处会 **Stack Overflow**，
  覆盖栈段之外的内存；
- 本程序开 **2048 字节**，剩余约 600 字节余量，足够安全；
- 栈段的初始化由 `STACK SEGMENT STACK` 完成，不需要手工设置 SS:SP。

> 如果使用 C 版本：x64 下 `fib` 每层约 0x50 字节，100 层约 8KB，
> Windows 默认线程栈 1MB，远不会溢出。

## 5. 单步跟踪：调用与返回时的栈变化

为了记录每一层的 SP，本报告使用了一个**插桩版**（只在 FIB 入口和返回处把 SP 存入数组，
记录前后的 PUSH/POP 成对出现，不改变栈帧大小），固定 `n = 5` 运行。
下面的数据来自实际运行；因为插桩不改变栈帧，所以在 DEBUG 中单步也会看到相同的 SP 变化。

### 5.1 跟踪记录

固定 n = 5，程序输出的原始记录（`C` = 进入/调用，`R` = 返回，第三列是 SP）：

```text
C 5 07FE
C 4 07F0
C 3 07E2
C 2 07D4
C 1 07C6
R 1 07C6
C 0 07C6
R 0 07C6
R 2 07D4
C 1 07D4
R 1 07D4
R 3 07E2
C 2 07E2
R 2 07E2
R 4 07F0
C 3 07F0
R 3 07F0
R 5 07FE
```

整理成表：

| 序号 | 事件 | n | 进入/返回时 SP | 说明 |
| --- | --- | --- | --- | --- |
| 1 | C | 5 | 07FE | main 中的 CALL 压入返回地址，第一层开始 |
| 2 | C | 4 | 07F0 | 上一层的栈帧共 14 字节，SP 减 0EH |
| 3 | C | 3 | 07E2 | 再减 14 字节 |
| 4 | C | 2 | 07D4 | 再减 14 字节 |
| 5 | C | 1 | 07C6 | 递归出口层（最深，5 层活动记录） |
| 6 | R | 1 | 07C6 | 恢复 12 字节后 SP 回到进入值，RET 再弹返回地址 |
| 7 | C | 0 | 07C6 | F(1) 返回后 F(2) 再调用 F(0)，复用同一段栈空间 |
| 8 | R | 0 | 07C6 | 出口返回 |
| 9 | R | 2 | 07D4 | F(0) 返回后，F(2) 完成并返回 |
| 10 | C | 1 | 07D4 | F(3) 调用已经算好的 F(1)（命中记忆表） |
| 11 | R | 1 | 07D4 | 立即返回 |
| 12 | R | 3 | 07E2 | F(3) 完成，返回 |
| 13 | C | 2 | 07E2 | F(4) 调用已经算好的 F(2) |
| 14 | R | 2 | 07E2 | 立即返回 |
| 15 | R | 4 | 07F0 | F(4) 完成，返回 |
| 16 | C | 3 | 07F0 | F(5) 调用已经算好的 F(3) |
| 17 | R | 3 | 07F0 | 立即返回 |
| 18 | R | 5 | 07FE | 最外层返回，栈完全恢复到 main 调用之前 |

### 5.2 观察结论

1. **每次调用**：`CALL` 先压入 2 字节返回地址，进入被调用者后再压入 12 字节，
   所以嵌套一层 SP 正好减少 `14 = 0EH` 字节：
   `07FE → 07F0 → 07E2 → 07D4 → 07C6`。
2. **每次返回**：
   - 先执行 5 次 `POP` 和 `POP BP`，SP 从 `E-12` 回到 `E`；
   - 再执行 `RET`，弹出返回地址，SP 变成 `E+2`，回到调用者的栈帧；
   - 记录点是在 `POP BP` 之后、`RET` 之前，所以 R 行显示的 SP 等于该层进入值。
3. **栈空间复用**：`F(1)` 返回后，`F(2)` 调用 `F(0)` 的进入 SP 仍然是 `07C6`；
   `F(3)` 调用 `F(1)` 时进入 SP 是 `07D4`。说明返回后的栈空间被后续调用重复使用，
   最大占用量不会随调用总次数增加，只取决于**同时活动的层数**。
4. n=5 时同时最多 5 层，占用 `5 × 14 = 70` 字节；
   n=100 时最多 100 层，占用 `100 × 14 = 1400` 字节，与第 4 节计算一致。

### 5.3 用 DEBUG 手工复现

本次汇编时 FIB 的入口偏移为 `00A7`（代码若有改动，请先用 `u` 确认）。可以这样单步观察：

```text
C:\DEBUG.EXE fib.exe
u 00a7                 ; 反汇编 FIB 入口，确认地址
g 00a7                 ; 运行到 FIB 入口；程序提示输入时输入 5
r                      ; 查看寄存器，注意 SS:SP
t                      ; 单步执行 PUSH BP、MOV BP,SP、5 个 PUSH……
d ss:sp                ; 查看栈顶保存的 BP、n 和返回地址
g 00a7                 ; 继续运行到下一次进入 FIB（递归调用）
p                      ; 在 CALL FIB 处执行整个调用，观察返回后 SP 恢复
t                      ; 单步执行 RET，观察 SP + 2
q
```

> `g 00a7` 中的 `00a7` 是本次汇编的偏移；如果修改了代码，先用 `u` 查看新的入口地址。

## 6. 运行结果

### 6.1 汇编程序（DOSBox + MASM/LINK）

```
C:\HW5>fib
Please input n (1-100): 10
F(10) = 55

C:\HW5>fib
Please input n (1-100): 24
F(24) = 46368

C:\HW5>fib
Please input n (1-100): 25
F(25) = 75025

C:\HW5>fib
Please input n (1-100): 100
F(100) = 354224848179261915075
```

完整测试结果：

| n | F(n) | 说明 |
| --- | --- | --- |
| 1 | 1 | 最小输入 |
| 2 | 1 | 递归出口 |
| 10 | 55 | 常规测试 |
| 24 | 46368 | 16 位无符号能表示的最大项 |
| 25 | 75025 | 超过 16 位，验证 80 位运算 |
| 46 | 1836311903 | 有符号 32 位能表示的最大项 |
| 47 | 2971215073 | 无符号 32 位可表示 |
| 50 | 12586269025 | 超过 32 位 |
| 99 | 218922995834555169026 | 21 位十进制 |
| 100 | 354224848179261915075 | 题目最大输入 |

非法输入会输出错误提示并返回 DOS（错误码 1）：

| 输入 | 结果 |
| --- | --- |
| 0 | `Input error! n must be in 1..100.` |
| 101 | 同上 |
| abc | 同上 |
| 空行 | 同上 |
| 12345 / 65536 | 同上（解析过程中一旦超过 100 就拒绝） |

### 6.2 C 程序（MinGW GCC）

```
Please input n (1-100): 10
F(10) = 55

Please input n (1-100): 100
F(100) = 354224848179261915075
```

## 7. C 语言实现与反汇编注释

### 7.1 C 实现

`fib.c` 采用与汇编相同的记忆化递归，并用 GCC 的 `unsigned __int128`
保存结果（F(100) 只需要 69 位）：

```c
typedef unsigned __int128 u128;

static u128 memo[101];
static unsigned char valid[101];

u128 fib(int n)
{
    if (n <= 1) {                 /* 递归出口 */
        memo[n] = (u128)n;
        valid[n] = 1;
        return memo[n];
    }

    if (valid[n])                 /* 已经算过，直接返回 */
        return memo[n];

    memo[n] = fib(n - 1) + fib(n - 2);   /* 递归调用 */
    valid[n] = 1;
    return memo[n];
}
```

编译命令（`-O0` 关闭优化，便于观察递归和栈帧）：

```bash
gcc -O0 -fno-omit-frame-pointer -g fib.c -o fib_c.exe
```

### 7.2 反汇编（Intel 语法，已加注释）

获取命令：

```bash
objdump -d -M intel --no-show-raw-insn fib_c.exe
```

`fib` 函数的完整反汇编及注释如下（地址来自本次编译）：

```asm
0000000000401550 <fib>:
  401550  push   rbp                  ; 保存调用者的帧指针
  401551  mov    rbp,rsp              ; 建立本函数的栈帧
  401554  sub    rsp,0x40             ; 分配 64 字节局部空间（16 字节对齐）
  401558  mov    [rbp+0x10],ecx       ; Windows x64：第 1 个参数 n 在 ECX
                                       ; 调用者为被调用者预留了影子空间，这里保存 n
  40155b  cmp    dword ptr [rbp+0x10],1
  40155f  jg     4015c1 <fib+0x71>    ; if (n > 1) 跳到记忆表检查

  ; ---------- n <= 1：递归出口 ----------
  401561  mov    ecx,[rbp+0x10]       ; ecx = n
  401564  movsxd rcx,ecx               ; 符号扩展为 64 位下标
  401567  mov    rax,rcx               ; __int128 的低 64 位 = n
  40156a  sar    rcx,0x3f              ; 取 n 的符号位（n≥0 时为 0）
  40156e  mov    rdx,rcx               ; __int128 的高 64 位 = 0
  401571  mov    ecx,[rbp+0x10]        ; 重新取 n 作为数组下标
  401574  movsxd rcx,ecx
  401577  shl    rcx,0x4               ; n × 16：每个 u128 元素 16 字节
  40157b  mov    r8,rcx
  40157e  lea    rcx,[rip+0x6abb]      ; rcx = &memo
  401585  mov    [r8+rcx],rax          ; memo[n] 低 64 位 = n
  401589  mov    [r8+rcx+0x8],rdx      ; memo[n] 高 64 位 = 0
  40158e  mov    eax,[rbp+0x10]
  401591  cdqe
  401593  lea    rdx,[rip+0x7106]      ; rdx = &valid
  40159a  mov    byte ptr [rax+rdx],1  ; valid[n] = 1
  40159e  mov    eax,[rbp+0x10]        ; 下面读取 memo[n] 作为返回值
  4015a1  cdqe
  4015a3  shl    rax,0x4
  4015a7  mov    rdx,rax
  4015aa  lea    rax,[rip+0x6a8f]      ; rax = &memo
  4015b1  lea    rdx,[rdx+rax]
  4015b5  mov    rax,[rdx]             ; 低 64 位
  4015b8  mov    rdx,[rdx+0x8]         ; 高 64 位
  4015bc  jmp    401672 <fib+0x122>    ; 跳到统一返回处

  ; ---------- n > 1：检查 valid[n] ----------
  4015c1  mov    eax,[rbp+0x10]
  4015c4  cdqe
  4015c6  lea    rdx,[rip+0x70d3]      ; rdx = &valid
  4015cd  movzx  eax,byte ptr [rax+rdx] ; al = valid[n]
  4015d1  test   al,al
  4015d3  je     4015f5 <fib+0xa5>     ; valid[n]==0 → 需要递归计算
  4015d5  mov    eax,[rbp+0x10]        ; 已算过：取 memo[n] 的两个 64 位字
  4015d8  cdqe
  4015da  shl    rax,0x4
  4015de  mov    rdx,rax
  4015e1  lea    rax,[rip+0x6a58]      ; rax = &memo
  4015e8  lea    rdx,[rdx+rax]
  4015ec  mov    rax,[rdx]
  4015ef  mov    rdx,[rdx+0x8]
  4015f3  jmp    401672 <fib+0x122>    ; 直接返回

  ; ---------- memo[n] = fib(n-1) + fib(n-2) ----------
  4015f5  mov    eax,[rbp+0x10]
  4015f8  sub    eax,0x1
  4015fb  mov    ecx,eax               ; 参数 = n-1
  4015fd  call   401550 <fib>          ; 递归调用 fib(n-1)
  401602  movaps [rbp-0x10],xmm0       ; 128 位返回值在 XMM0，保存
  401606  mov    eax,[rbp+0x10]
  401609  sub    eax,0x2
  40160c  mov    ecx,eax               ; 参数 = n-2
  40160e  call   401550 <fib>          ; 递归调用 fib(n-2)
  401613  movaps [rbp-0x20],xmm0       ; 保存第二个返回值
  401617  mov    rax,[rbp-0x10]        ; 第一个结果低 64 位
  40161b  mov    rdx,[rbp-0x8]         ; 第一个结果高 64 位
  40161f  add    rax,[rbp-0x20]        ; 低 64 位相加
  401623  adc    rdx,[rbp-0x18]        ; 高 64 位带进位相加（对应汇编的 ADC 链）
  401627  mov    ecx,[rbp+0x10]        ; 下面计算 &memo[n]
  40162a  movsxd rcx,ecx
  40162d  shl    rcx,0x4
  401631  mov    r8,rcx
  401634  lea    rcx,[rip+0x6a05]      ; rcx = &memo
  40163b  mov    [r8+rcx],rax          ; memo[n] 低 64 位 = 和
  40163f  mov    [r8+rcx+0x8],rdx      ; memo[n] 高 64 位 = 和
  401644  mov    eax,[rbp+0x10]
  401647  cdqe
  401649  lea    rdx,[rip+0x7050]      ; rdx = &valid
  401650  mov    byte ptr [rax+rdx],1  ; valid[n] = 1
  401654  mov    eax,[rbp+0x10]        ; 读取 memo[n] 作为返回值
  401657  cdqe
  401659  shl    rax,0x4
  40165d  mov    rdx,rax
  401660  lea    rax,[rip+0x69d9]      ; rax = &memo
  401667  lea    rdx,[rdx+rax]
  40166b  mov    rax,[rdx]
  40166e  mov    rdx,[rdx+0x8]

  ; ---------- 统一返回 ----------
  401672  mov    [rbp-0x10],rax        ; 把 128 位结果暂存到局部变量
  401676  mov    [rbp-0x8],rdx
  40167a  movdqa xmm0,[rbp-0x10]       ; MS x64 ABI：__int128 返回值放在 XMM0
  40167f  add    rsp,0x40              ; 释放 64 字节局部空间
  401683  pop    rbp                   ; 恢复调用者的帧指针
  401684  ret                          ; 返回到调用者
```

### 7.3 反汇编要点说明

- **函数序言** `push rbp / mov rbp,rsp / sub rsp,0x40`：
  建立 x64 栈帧，64 字节局部空间用于保存两次递归的 128 位返回值。
- **参数传递**：Windows x64 调用约定下，第一个整型参数放在 `ECX`，
  函数把它保存到 `[rbp+0x10]`（调用者预留的影子空间）。
- **返回值**：Windows x64 的 `__int128` 返回值在 `XMM0` 中，
  所以两次 `call fib` 之后都用 `movaps [rbp-0x10],xmm0` 保存结果；
  函数返回前再 `movdqa xmm0,[rbp-0x10]`。
- **递归调用**：`sub eax,1 / mov ecx,eax / call fib` 对应 `fib(n-1)`，
  `sub eax,2` 后再次 `call fib` 对应 `fib(n-2)`。
- **128 位加法**：`add rax,...` + `adc rdx,...` 与汇编程序中
  5 个字的 `ADC` 循环本质相同，都是低位相加、进位传给高位。
- **栈帧大小**：本函数每层是 `0x40` 字节局部空间 + 8 字节旧 RBP + 8 字节返回地址
  ≈ 80 字节；递归 100 层约 8KB，Windows 默认 1MB 线程栈足够。

### 7.4 与 16 位汇编版本的对照

| 项目 | 16 位 DOS 汇编 | x64 C |
| --- | --- | --- |
| 参数 n | AX 寄存器 | ECX 寄存器 |
| 返回值 | 写入全局 MEMO[n] | XMM0（128 位） |
| 栈帧指针 | BP | RBP |
| 每层栈帧 | 14 字节 | 约 0x50 字节 |
| 多字加法 | 5 字 `ADC` 循环 | `ADD` + `ADC` 两个 64 位字 |
| 递归调用 | `CALL FIB` | `CALL fib` |
| 递归深度 | 100 | 100 |

## 8. 编译与运行方法

### 8.1 汇编版本（DOSBox）

把仓库根目录挂载为 C:，然后：

```dos
mount c e:\myassembly
c:
cd hw5
C:\MASM.EXE fib.asm;
C:\LINK.EXE fib;
FIB.EXE
```

> 注意：本环境的 DOSBox 中 `set PATH=C:\` 后直接敲 `masm`/`link` 可能提示
> `Illegal command`，所以这里使用带盘符的绝对路径调用工具。

运行后按提示输入 1～100 的数字。

### 8.2 C 版本（MinGW GCC）

```bash
cd hw5
gcc -O0 -fno-omit-frame-pointer -g fib.c -o fib_c.exe
./fib_c.exe
```

## 9. 小结

1. 递归公式本身没有改变，但用 **记忆化** 把指数级的重复计算降为线性级，
   使 n=100 可以在瞬间算完；
2. 16 位无符号寄存器只能精确表示到 F(24)，本程序用 **5 字（80 位）多精度整数**
   和 `ADC` 进位链，正确输出了 F(100) 的 21 位十进制结果；
3. 通过真实的调用/返回跟踪可以看到：每层递归固定占用 **14 字节** 栈空间，
   `CALL` 压返回地址、`PUSH BP` 等压 12 字节，`RET` 时全部恢复；
4. n=100 时最大活动层数为 100 层，需要 1400 字节，本程序初始化 **2KB 栈**，
   不会发生 Stack Overflow；
5. C 版本的反汇编展示了同样的递归结构、帧指针和进位加法，
   与 16 位汇编形成对照。
