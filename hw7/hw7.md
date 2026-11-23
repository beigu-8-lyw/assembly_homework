# 作业 7：多模块实现输出日历

> 题目：改写作业 6，采用多模块方式（按逻辑功能至少分为 3 个以上源程序），
> 在多模块下尝试过程调用及宏汇编（Macro）机制的实现；
> 比较“一个代码段中、多个代码段间、多个文件间” `call` 指令对应的机器码有什么不同，
> 执行时 CS、IP 的保存和恢复方式有什么不同，并单步观察 CALL/RET 前后 CS、IP、SP 和栈内容的变化。

```
C:\HW7>cal7
Please input year (1900-2099): 2026
Please input month (1-12): 11

2026  November
Su Mo Tu We Th Fr Sa
 1  2  3  4  5  6  7
 8  9 10 11 12 13 14
15 16 17 18 19 20 21
22 23 24 25 26 27 28
29 30
```

## 1. 文件说明

| 文件 | 说明 |
| --- | --- |
| `macros.inc` | 公共宏定义：`PRINT_STR`、`PUTCH`、`NEWLINE`、`PUSH4`、`POP4` |
| `main.asm` | 模块 1：栈段 + 数据段 + 主程序 `START` |
| `input.asm` | 模块 2：键盘输入 `READ_NUM`（与 `main.asm` 共用 CODE 段） |
| `calc.asm` | 模块 3：日期计算 `IS_LEAP` / `DAYS_IN_MONTH` / `GET_START_COL`（独立段 CALC） |
| `print.asm` | 模块 4：输出 `PRINT_DEC` / `PRINT_HEADER` / `PRINT_GRID`（独立段 PRINTC） |
| `MAIN.LST` 等 | 四个模块的 MASM 列表文件，含每条指令的机器码和宏展开 |
| `CAL7.EXE` / `CAL7.MAP` | 链接产物和映射文件（段地址、入口点） |
| `CAL7_U.TXT` | 用 DEBUG `u` 反汇编 `CAL7.EXE` 的原始输出（运行时地址） |
| `calltest/` | 演示程序：三种调用方式各一次，用于单步观察 CALL/RET |
| `calltest/trace.txt` | DEBUG 单步跟踪的原始输出 |
| `hw7.md` | 本说明文档 |

### 要求与实现对照

| 题目要求 | 实现位置 |
| --- | --- |
| 1. 至少 3 个源程序 | 4 个源程序：`main.asm`、`input.asm`、`calc.asm`、`print.asm`，另加 `macros.inc` |
| 1. 过程调用 | 6 个过程，跨模块用 `EXTRN`/`PUBLIC` + FAR 调用 |
| 1. 宏汇编机制 | `macros.inc` 中的 5 个宏，第 3 节给出展开过程 |
| 2. 比较不同场景的 call 机器码 | 第 4 节：E8 / 9A 的对比表和真实字节 |
| 2. 单步观察 CS、IP、SP 与栈 | 第 5 节：DEBUG 单步 trace 和逐条分析 |

## 2. 模块划分

### 2.1 分工

| 模块 | 段 | 内容 | 对外符号 |
| --- | --- | --- | --- |
| `main.asm` | STACK / DATA / CODE | 栈、全部数据、主程序 | `START`（入口）、数据变量 |
| `input.asm` | CODE（与 main 合并） | 输入并校验数字 | `READ_NUM` |
| `calc.asm` | CALC | 闰年、月天数、起始列 | `IS_LEAP`、`DAYS_IN_MONTH`、`GET_START_COL` |
| `print.asm` | PRINTC | 十进制输出、表头、月历网格 | `PRINT_DEC`、`PRINT_HEADER`、`PRINT_GRID` |

这样划分后：

- **数据集中在 `main.asm`**，用 `PUBLIC` 导出，其他模块用 `EXTRN` 引用；
- **输入模块与主程序共用一个代码段**，因此 `CALL READ_NUM` 是“跨文件但同段”的近调用；
- **计算、输出各用独立代码段**，主程序调用它们必须用远调用。

### 2.2 跨模块符号：PUBLIC / EXTRN

定义方（`main.asm`）：

```asm
DATA SEGMENT PUBLIC 'DATA'
    PUBLIC MSG_YEAR, MSG_MON, MSG_ERR, CRLF, WEEKHEAD
    PUBLIC MNAMEPTR, MDTAB, BUF
    PUBLIC YEAR, MONTH, STARTCOL, DAYS
    ...
DATA ENDS
```

引用方（`calc.asm`、`print.asm`、`input.asm`）：

```asm
EXTRN MDTAB:BYTE
EXTRN YEAR:WORD, MONTH:WORD, STARTCOL:WORD, DAYS:WORD
EXTRN MNAMEPTR:WORD, WEEKHEAD:BYTE, CRLF:BYTE
EXTRN BUF:BYTE, CRLF:BYTE
```

过程也用同样方式导出/导入，并且要写清楚 NEAR/FAR：

```asm
; main.asm
EXTRN READ_NUM:NEAR
EXTRN DAYS_IN_MONTH:FAR, GET_START_COL:FAR
EXTRN PRINT_HEADER:FAR, PRINT_GRID:FAR

; calc.asm
PUBLIC IS_LEAP, DAYS_IN_MONTH, GET_START_COL
```

### 2.3 空的同名 DATA 段

`calc.asm` 等模块要访问 `MDTAB`、`YEAR` 这些变量，必须让汇编器知道
“数据在 DATA 段”，才能写出正确的 `DS:` 寻址。做法是在这些模块里声明一个
**同名的空段**：

```asm
DATA SEGMENT PUBLIC 'DATA'
DATA ENDS
```

段名、`PUBLIC` 组合类型、`'DATA'` 类名都与 `main.asm` 相同，
LINK 会把它们合并成同一个段（空段不增加长度）。这样各模块都能写：

```asm
    ASSUME CS:CALC, DS:DATA
```

而不需要每个过程重新设置 `DS`——`DS` 在 `START` 里设置一次后一直有效。

### 2.4 链接后的段布局

`CAL7.MAP`：

```text
 Start  Stop   Length Name                   Class
 00000H 003FFH 00400H STACK
 00400H 004EFH 000F0H DATA                   DATA
 004F0H 005AEH 000BFH CODE                   CODE
 005B0H 0065FH 000B0H CALC                   CODE
 00660H 0072AH 000CBH PRINTC                 CODE

Program entry point at 004F:0000
```

- `CODE` = `main.asm` 的代码（0x70 字节）+ `input.asm` 的代码（0x4F 字节）；
- `CALC`、`PRINTC` 是两个独立的远段；
- 入口 `004F:0000` 是 `CODE` 段的 `START`。

程序装入内存后（DEBUG 观察到的实际值）：

| 段 | 映射文件（相对） | 运行时 |
| --- | --- | --- |
| PSP | — | 075A |
| STACK | 0000 | 076A |
| DATA | 0040 | 07AA |
| CODE | 004F | 07B9 |
| CALC | 005B | 07C5 |
| PRINTC | 0066 | 07D0 |

### 2.5 编译与链接

```dos
C:\MASM.EXE main.asm,,main.lst;
C:\MASM.EXE input.asm,,input.lst;
C:\MASM.EXE calc.asm,,calc.lst;
C:\MASM.EXE print.asm,,print.lst;
C:\LINK.EXE main+input+calc+print,cal7,cal7.map;
CAL7.EXE
```

四个源程序分别汇编成 `MAIN.OBJ`、`INPUT.OBJ`、`CALC.OBJ`、`PRINT.OBJ`，
再由 LINK 合并、解析外部符号、生成可执行文件。

## 3. 宏汇编机制

### 3.1 宏定义（`macros.inc`）

```asm
PRINT_STR MACRO msg
    LEA  DX, msg
    MOV  AH, 09H
    INT  21H
ENDM

PUTCH MACRO ch
    MOV  DL, ch
    MOV  AH, 02H
    INT  21H
ENDM

NEWLINE MACRO
    PUTCH 0DH
    PUTCH 0AH
ENDM

PUSH4 MACRO r1, r2, r3, r4
    PUSH r1
    PUSH r2
    PUSH r3
    PUSH r4
ENDM

POP4 MACRO r1, r2, r3, r4
    POP  r4
    POP  r3
    POP  r2
    POP  r1
ENDM
```

各模块用 `INCLUDE macros.inc` 引入，宏是**汇编阶段的文本替换**，
不会生成 `CALL`/`RET`，也没有栈帧开销。

### 3.2 宏展开（摘自 `PRINT.LST`）

带参数的宏 `PRINT_STR CRLF`：

```text
    PRINT_STR CRLF                ; 空一行
0020  8D 16 0000 E      1    LEA  DX, CRLF
0024  B4 09             1    MOV  AH, 09H
0026  CD 21             1    INT  21H
```

`PUTCH ' '`：

```text
    PUTCH ' '
002E  B2 20             1    MOV  DL, ' '
0030  B4 02             1    MOV  AH, 02H
0032  CD 21             1    INT  21H
```

嵌套宏 `NEWLINE`（展开层次标记为 `2`，表示它是宏里再展开的宏）：

```text
    NEWLINE
00BA  B2 0D             2    MOV  DL, 0DH
00BC  B4 02             2    MOV  AH, 02H
00BE  CD 21             2    INT  21H
00C0  B2 0A             2    MOV  DL, 0AH
00C2  B4 02             2    MOV  AH, 02H
00C4  CD 21             2    INT  21H
```

`PUSH4 AX, DX, SI, DI` / `POP4 AX, DX, SI, DI`：

```text
    PUSH4 AX, DX, SI, DI
001C  50                    1    PUSH AX
001D  52                    1    PUSH DX
001E  56                    1    PUSH SI
001F  57                    1    PUSH DI
    ...
    POP4 AX, DX, SI, DI
0059  5F                    1    POP  DI
005A  5E                    1    POP  SI
005B  5A                    1    POP  DX
005C  58                    1    POP  AX
```

列表文件末尾还会统计每个宏被展开的次数：

```text
NEWLINE  . . . . . . . . . . . .      2
POP4 . . . . . . . . . . . . . .      4
PRINT_STR  . . . . . . . . . . .      3
PUSH4  . . . . . . . . . . . . .      4
PUTCH  . . . . . . . . . . . . .      3
```

### 3.3 宏与过程的比较

| 项目 | 宏（Macro） | 过程（PROC） |
| --- | --- | --- |
| 展开时机 | 汇编阶段文本替换 | 运行时 `CALL` 跳转 |
| 代码体积 | 每用一次复制一份 | 只有一份 |
| 运行开销 | 无 CALL/RET、无栈操作 | 每次调用压/弹返回地址 |
| 参数 | 可以是寄存器名、立即数、字符串等任意文本 | 只能通过寄存器/内存/栈传递 |
| 调试 | 列表文件中能看到展开后的指令 | 可以单步进入过程 |
| 适用 | 短小、频繁、参数灵活的代码 | 较长、多处复用、需要独立调试的代码 |

本程序把“输出字符串/字符”这类**短小频繁**的操作做成宏，
把“计算、排版”这类**较长**的逻辑做成过程，两者结合使用。

## 4. `call` 指令的机器码对比

### 4.1 场景与机器码

| 场景 | 例子 | 列表文件中的机器码 | 链接后（EXE） |
| --- | --- | --- | --- |
| 同一代码段、同一文件 | `callm.asm`：`CALL LOCAL_PROC` | `E8 0010 R` | `E8 0D 00` |
| 同一代码段、跨文件 | `main.asm`：`CALL READ_NUM` | `E8 0000 E` | `E8 64 00` |
| 同一代码段、跨文件 | `callm.asm`：`CALL REMOTE_NEAR` | `E8 0000 E` | `E8 1A 00` |
| 不同代码段、同一文件（作业 6） | `CALL FAR PTR DAYS_IN_MONTH` | `9A 0034 ---- R` | `9A 34 00 4F 00` |
| 不同代码段、跨文件 | `main.asm`：`CALL FAR PTR DAYS_IN_MONTH` | `9A 0000 ---- E` | `9A 34 00 5B 00` |
| 不同代码段、跨文件 | `callm.asm`：`CALL FAR PTR REMOTE_FAR` | `9A 0000 ---- E` | `9A 00 00 23 00`（文件内） |

结论很明确：

- **机器码格式只取决于“近调用还是远调用”**，与“同文件/跨文件”无关：
  - 只要最终在**同一个段**里，就是 `E8` + 16 位相对位移（3 字节）；
  - 只要**跨段**，就是 `9A` + 16 位偏移 + 16 位段地址（5 字节）。
- “多个文件”本身不改变指令格式；跨文件时如果各模块的代码段同名同类，
  LINK 会把它们合并成一个段，`CALL` 仍然是近调用 `E8`。

### 4.2 列表文件里的 `R` 和 `E`

```text
CALC.LST :
 0044  E8 0000 R      CALL IS_LEAP            ; 同段，段内可重定位
 0088  9A 0034 ---- R CALL DAYS_IN_MONTH      ; 同段远调用

MAIN.LST :
 0009  E8 0000 E      CALL READ_NUM           ; 外部符号
 0039  9A 0000 ---- E CALL FAR PTR DAYS_IN_MONTH
```

- `R`（Relocatable）：符号在本模块内，偏移已知或可由 LINK 计算，但地址字段仍是重定位项；
- `E`（External）：符号在别的模块，汇编时完全不知道地址，偏移和段地址都留给 LINK。

### 4.3 链接后的真实字节

`CAL7.EXE`（链接结果）：

```text
CODE:0009  E8 64 00           CALL 0070        ; READ_NUM（跨文件、同段）
CODE:0039  9A 34 00 5B 00     CALL 05B0:0034   ; DAYS_IN_MONTH（跨段）
CODE:004C  9A 5C 00 5B 00     CALL 05B0:005C   ; GET_START_COL
CODE:0054  9A 1C 00 66 00     CALL 0660:001C   ; PRINT_HEADER
CODE:0059  9A 5E 00 66 00     CALL 0660:005E   ; PRINT_GRID
CALC:0044  E8 B9 FF           CALL 0000        ; IS_LEAP（同段）
CALC:0088  9A 34 00 5B 00     CALL 05B0:0034   ; 同段远调用
PRINTC:002B E8 D2 FF          CALL 0000        ; PRINT_DEC（同段）
```

用 DEBUG 装入后看到的是**运行时地址**：

```text
07B9:0009 E86400        CALL 0070
07B9:0039 9A3400C507    CALL 07C5:0034
07B9:004C 9A5C00C507    CALL 07C5:005C
07B9:0054 9A1C00D007    CALL 07D0:001C
07B9:0059 9A5E00D007    CALL 07D0:005E
```

映射文件里 CALC 的起始位置 `05B0` 是**字节偏移**，换算成节（paragraph，16 字节）
就是 `005B`；EXE 文件里 `9A` 的段字段存的正是这个相对节值：

```text
文件中的段字段 005B  +  装入段基址 076A  =  运行时段地址 07C5
文件中的段字段 0066  +  装入段基址 076A  =  运行时段地址 07D0
```

（不能直接把字节偏移 `05B0` 和段基址 `076A` 相加——两者的单位不同。）

DOS 装入 EXE 时，根据重定位表给每个 `9A` 指令的段字段加上装入基址。
所以**远调用的段地址是装入时才最终确定的**，而近调用的 `E8` 是相对位移，
链接后就不再需要重定位。

### 4.4 CS、IP 的保存与恢复

| 调用类型 | 压栈内容 | SP 变化 | 返回指令 | 恢复方式 |
| --- | --- | --- | --- | --- |
| 近调用 `E8` | 只压 IP（2 字节） | -2 | `RET`（C3） | 弹出 IP，CS 不变 |
| 远调用 `9A` | 先压 CS，再压 IP（4 字节） | -4 | `RETF`（CB） | 先弹 IP，再弹 CS |

注意：`CALC` 段内部 `CALL DAYS_IN_MONTH`（`9A`）虽然 CS 的值没有变化，
但仍然是**远调用**：照样压入 CS:IP 共 4 字节，返回时用 `RETF`。

## 5. 单步观察 CALL/RET

### 5.1 演示程序 `calltest`

`calltest/` 下三个模块，连续执行三种调用：

```asm
; callm.asm
START:
    CALL LOCAL_PROC          ; ① 同段、同文件   E8
    CALL REMOTE_NEAR         ; ② 同段、跨文件   E8
    CALL FAR PTR REMOTE_FAR  ; ③ 跨段、跨文件   9A
    MOV  AX, 4C00H
    INT  21H

LOCAL_PROC PROC NEAR
    MOV  AX, 1111H
    RET
LOCAL_PROC ENDP
```

```asm
; calln.asm：与 callm.asm 共用 CODE 段
REMOTE_NEAR PROC NEAR
    MOV  BX, 2222H
    RET
REMOTE_NEAR ENDP

; callf.asm：独立段 FARCODE
REMOTE_FAR PROC FAR
    MOV  CX, 3333H
    RET
REMOTE_FAR ENDP
```

链接后：

```text
 Start  Stop   Length Name
 00000H 001FFH 00200H STACK
 00200H 00223H 00024H CODE
 00230H 00233H 00004H FARCODE

Program entry point at 0020:0000
```

### 5.2 DEBUG 命令

```text
C:\DEBUG.EXE calltest.exe
u                         ; 反汇编，确认三种 CALL 的机器码
r                         ; 查看初始 CS:IP、SS:SP
t                         ; 单步执行 CALL LOCAL_PROC
d 076a:01f0 l 20          ; 查看栈内容
t                         ; MOV AX,1111
t                         ; RET
...
```

> 本次运行 `SS=076A`、`SP=0200`；`d` 命令使用实际段值。
> 完整的命令序列和输出见 `calltest/tracecmd.txt`、`calltest/trace.txt`。

### 5.3 跟踪记录

初始状态：

```text
AX=FFFF  BX=0000  CX=0234  DX=0000  SP=0200  BP=0000  SI=0000  DI=0000
DS=075A  ES=075A  SS=076A  CS=078A  IP=0000
078A:0000 E80D00   CALL 0010
078A:0003 E81A00   CALL 0020
078A:0006 9A00008D07 CALL 078D:0000
```

**① 近调用（同段同文件）**

```text
-t
AX=FFFF ... SP=01FE ...
CS=078A  IP=0010
-d 076a:01f0 l 20
076A:01F0  00 00 00 00 FF FF 00 00-10 00 8A 07 A3 01 03 00
076A:0200  E8 0D 00 E8 1A 00 9A 00-00 8D 07 B8 00 4C CD 21
```

进入过程后 `SP: 0200 → 01FE`（-2），`CS` 不变，栈顶 `01FE` 处是 `03 00`，
即返回地址 `IP=0003`。

> 说明：`01F8~01FD` 的 `10 00 8A 07 A3 01` 不是 CALL 压入的返回地址，
> 而是 DEBUG 用 TF 单步时，指令执行完触发 INT 1、由 CPU 自动压入的
> IP、CS、FLAGS 三个字（`0x01A3` 的 bit8 就是 TF=1）。真正属于本次 CALL 的
> 只有 `01FE` 处的 `03 00`。

执行 `RET` 后：

```text
AX=1111 ... SP=0200 ...
CS=078A  IP=0003
```

`SP` 恢复为 `0200`，`IP` 回到 `0003`。

**② 近调用（同段跨文件）**

```text
-t
AX=1111 ... SP=01FE ...
CS=078A  IP=0020
-d 076a:01f0 l 20
076A:01F0  00 00 00 00 11 11 00 00-20 00 8A 07 A3 01 06 00
```

`SP` 同样 `0200 → 01FE`，`CS` 仍是 `078A`，栈顶是返回地址 `06 00`（`IP=0006`）。
`REMOTE_NEAR` 在另一个文件里，但和 `LOCAL_PROC` 在同一个段，所以行为完全一样。

**③ 远调用（跨段跨文件）**

```text
-t
AX=1111 BX=2222 ... SP=01FC ...
CS=078D  IP=0000
-d 076a:01f0 l 20
076A:01F0  00 00 11 11 00 00 00 00-8D 07 A3 01 0B 00 8A 07
```

进入过程后 `SP: 0200 → 01FC`（-4），`CS: 078A → 078D`，
栈顶 `01FC` 处依次是：

```text
01FC: 0B 00     ← 返回 IP = 000B
01FE: 8A 07     ← 返回 CS = 078A
```

执行 `RETF` 后：

```text
AX=1111 BX=2222 CX=3333 ... SP=0200 ...
CS=078A  IP=000B
```

`SP` 恢复 `0200`，`CS:IP` 同时恢复为 `078A:000B`。

### 5.4 汇总表

| 步骤 | 指令 | CS | IP | SP | 栈顶内容 |
| --- | --- | --- | --- | --- | --- |
| 初始 | — | 078A | 0000 | 0200 | — |
| ① 进入 `LOCAL_PROC` | `CALL 0010` | 078A | 0010 | 01FE | `01FE: 03 00` |
| ① 返回 | `RET` | 078A | 0003 | 0200 | — |
| ② 进入 `REMOTE_NEAR` | `CALL 0020` | 078A | 0020 | 01FE | `01FE: 06 00` |
| ② 返回 | `RET` | 078A | 0006 | 0200 | — |
| ③ 进入 `REMOTE_FAR` | `CALL 078D:0000` | 078D | 0000 | 01FC | `01FC: 0B 00` `01FE: 8A 07` |
| ③ 返回 | `RETF` | 078A | 000B | 0200 | — |

规律：

- **近调用**：`SP-2`，只保存 IP；`RET` 后 `SP+2`，CS 始终不变；
- **远调用**：`SP-4`，先保存 CS 再保存 IP（栈顶是 IP，下面是 CS）；`RETF` 后 `SP+4`，CS:IP 一起恢复；
- 栈顶地址 `0200` 是栈段末尾的“第一个空位”，`PUSH` 先减 `SP` 再写入，所以保存的字在 `01FE`（近）或 `01FC~01FF`（远）。

### 5.5 与作业 6 的对照

| 项目 | 作业 6（单文件两段） | 作业 7（多文件） |
| --- | --- | --- |
| 跨段调用 | `9A 0034 ---- R` | `9A 0000 ---- E` |
| 段地址来源 | 同模块的段，LINK 填 `004F` | 另一模块的段，LINK 填 `005B` |
| 同段调用 | `E8`（模块内） | `E8`（可跨文件，如 `READ_NUM`） |
| 运行行为 | 相同 | 相同 |

**跨文件本身并不改变 CALL/RET 的语义**，只是把“符号解析”从 MASM 推后到 LINK；
真正决定压 2 字节还是 4 字节的是 NEAR/FAR，也就是最终是否跨段。

## 6. 运行结果

### 6.1 汇编版本

```
C:\HW7>cal7
Please input year (1900-2099): 2026
Please input month (1-12): 11

2026  November
Su Mo Tu We Th Fr Sa
 1  2  3  4  5  6  7
 8  9 10 11 12 13 14
15 16 17 18 19 20 21
22 23 24 25 26 27 28
29 30
```

### 6.2 测试

| 输入 | 结果 |
| --- | --- |
| 2026-11 | 与题目示例一致 |
| 1900-01 | 1 号在 Mo 下（1900-01-01 是星期一） |
| 2000-02 | 29 天（400 年规则） |
| 2026-02 | 28 天，恰好 4 行 |
| 2099-12 | 31 天，年份上限 |
| 1899 / 2100 / 月份 0、13 / `abc` / 空行 | `Input error!` |

### 6.3 复现步骤

```dos
mount c e:\myassembly
c:
cd hw7
C:\MASM.EXE main.asm,,main.lst;
C:\MASM.EXE input.asm,,input.lst;
C:\MASM.EXE calc.asm,,calc.lst;
C:\MASM.EXE print.asm,,print.lst;
C:\LINK.EXE main+input+calc+print,cal7,cal7.map;
CAL7.EXE
```

单步演示：

```dos
cd calltest
C:\MASM.EXE callm.asm,,callm.lst;
C:\MASM.EXE calln.asm,,calln.lst;
C:\MASM.EXE callf.asm,,callf.lst;
C:\LINK.EXE callm+calln+callf,calltest,calltest.map;
C:\DEBUG.EXE calltest.exe
```

## 7. 小结

1. 把日历程序拆成 **4 个源程序 + 1 个宏文件**：主程序、输入、计算、输出。
   数据集中在 `main.asm` 并用 `PUBLIC` 导出，其他模块用 `EXTRN` 引用；
   同名空 `DATA SEGMENT PUBLIC 'DATA'` 让各模块都能 `ASSUME DS:DATA`。
2. **宏**在汇编阶段展开，没有 CALL/RET 和栈开销，适合短小频繁的操作；
   宏支持参数和嵌套（`NEWLINE` 内嵌 `PUTCH`），列表文件中能看到展开后的指令。
3. `call` 的机器码只有两种格式：同段近调用 `E8`（3 字节，只压 IP）、
   跨段远调用 `9A`（5 字节，压 CS:IP）。**同文件/跨文件不改变格式**，
   只影响由 MASM 还是 LINK 解析地址（列表中的 `R` 与 `E`）。
4. 远调用的段地址在 EXE 文件中是相对装入模块的值，DOS 装入时按重定位表加上基址；
   近调用的 `E8` 是相对位移，链接后即固定。
5. DEBUG 单步实测：近调用 `SP-2`、CS 不变；远调用 `SP-4`、CS:IP 一起保存；
   `RET` 弹 2 字节，`RETF` 弹 4 字节，栈指针和栈内容的变化与理论完全一致。
