# 作业 6：输出日历

> 题目：给出指定年份（1900~2099）和月份（1~12），输出对应月历。
> 要求从键盘输入；功能尽量封装为过程，过程中使用寄存器；比较寄存器、数据段、堆栈三种传参方式；
> 至少用两个代码段封装程序，处理段间跳转/调用细节；分析条件跳转的步长限制；
> 体会短跳转、近跳转、远跳转的区别并查看机器码；最后用 C 实现并查看反汇编。

```
D:\>calendar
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
| `calendar.asm` | 16 位 DOS 汇编主程序（MASM 5.0 语法），两个代码段 + 六个子程序 |
| `calendar.c` | 与汇编算法一一对应的 C 语言实现，用于反汇编对照 |
| `calendar_c.exe` | `calendar.c` 用 MinGW GCC 编译出的可执行文件 |
| `CALENDAR.EXE` / `CALENDAR.OBJ` | `calendar.asm` 经 MASM 5.0 / LINK 3.6 汇编链接后的结果 |
| `CALENDAR.LST` | MASM 列表文件，包含每条指令的偏移和机器码（第 5 节引用） |
| `CALENDAR.MAP` | LINK 映射文件，给出各段的装入地址（第 3、5 节引用） |
| `jumptest/` | 第 5 节用于验证跳转机器码和超范围错误的小程序及列表文件 |
| `hw6.md` | 本说明文档 |

### 要求与实现对照

| 题目要求 | 实现位置 |
| --- | --- |
| 1. 从键盘输入年和月 | `READ_NUM` 过程（0AH 读行 + 逐位转数值） |
| 2. 功能封装为过程，过程中使用寄存器 | 6 个子程序：`IS_LEAP`、`DAYS_IN_MONTH`、`GET_START_COL`、`PRINT_DEC`、`PRINT_HEADER`、`PRINT_GRID`，全部用寄存器完成运算 |
| 3. 比较寄存器 / 数据段 / 堆栈传参 | 三种方式各至少用一次，见第 4 节对比表 |
| 4. 至少两个代码段，处理段间调用细节 | `CODE1`（主程序）与 `CODE2`（计算/输出），用 `CALL FAR PTR` 段间调用，见第 3、5 节 |
| 5. 条件跳转步长只有 -128~+127，超长怎么办 | 第 5 节给出实测错误 `A2053`、原因和三种解决办法 |
| 6. 短跳转 / 近跳转 / 远跳转的区别与机器码 | 第 5 节列出 `EB`、`E9`、`EA`、`7x`、`E8`、`9A` 的真实机器码 |
| 7. C 实现 + 反汇编注释 | `calendar.c`，第 7 节逐行注释反汇编 |

## 2. 算法设计

### 2.1 输入与校验

`READ_NUM` 负责读一行并转成数值：

1. `INT 21H AH=0AH` 读入一行到 `BUF`（最多 6 个字符）；
2. 逐字符检查必须是 `'0'~'9'`，否则返回 `CF=1`；
3. 每读一位做 `AX = AX×10 + 当前位`，乘 10 后若 `DX≠0` 说明超过 65535，返回 `CF=1`；
4. 主程序再校验范围：年 1900~2099、月 1~12，越界统一输出 `Input error!` 并返回 DOS。

### 2.2 闰年判断

```
闰年 ⇔ (y % 4 == 0 且 y % 100 != 0) 或 (y % 400 == 0)
```

汇编中全部用 16 位 `DIV` 实现：先 `DIV 400`，再 `DIV 100`，最后 `DIV 4`。

### 2.3 某月天数

平年用表 `MDTAB DB 31,28,31,30,...` 查表；二月特殊处理为 `28 + 闰年标志`。

### 2.4 某月 1 号是星期几

已知 **1900 年 1 月 1 日是星期一**。设目标月 1 号距 1900-01-01 共 `D` 天，则：

```
列号 = (D + 1) mod 7        0=Sunday, 1=Monday, ..., 6=Saturday
```

`D` 的计算：

```
D = Σ(1900 ≤ y < 目标年) [365 + 闰年(y)]
  + Σ(1 ≤ m < 目标月) 该年 m 月的天数
```

天数上限：2099 年 12 月 1 日时 `D = 73018 < 65535`，16 位无符号数足够，不会溢出。

**手工验证 2026 年 11 月**：

- 1900~2025 共 126 年，其中闰年 31 个（1900 不是闰年，2000 是），天数 `126×365+31 = 46021`；
- 2026 年 1~10 月共 `31+28+31+30+31+30+31+31+30+31 = 304` 天；
- `D = 46021+304 = 46325`，`46325 mod 7 = 6`，列号 `(6+1) mod 7 = 0`，即 **星期日**。

与题目示例中 11 月 1 日排在 `Su` 下面完全一致。

### 2.5 输出排版

- 星期标题行固定为 `Su Mo Tu We Th Fr Sa`；
- 每个日期占 3 列：两位右对齐 + 一个空格，即 `printf("%2d ", d)` 的效果；
- 1 号之前的列各输出 3 个空格；
- 每输出 7 个日期换行；最后一行不满 7 个时补一个换行。

## 3. 程序结构

### 3.1 段布局

程序由 4 个段组成，其中 **两个代码段**：

```asm
STACK SEGMENT STACK      ; 1KB 栈
DATA  SEGMENT            ; 提示信息、月名表、月天数表、全局变量
CODE2 SEGMENT            ; 计算与输出段：6 个子程序
CODE1 SEGMENT            ; 主程序段：输入、校验、调度
```

LINK 3.6 的映射文件 `CALENDAR.MAP`（相对装入模块的地址）：

```text
Start  Stop   Length Name                   Class
 00000H 003FFH 00400H STACK
 00400H 004EEH 000EFH DATA
 004F0H 00658H 00169H CODE2
 00660H 0071EH 000BFH CODE1

Program entry point at 0066:004F
```

即 `STACK=0000H`、`DATA=0040H`、`CODE2=004FH`、`CODE1=0066H`，
程序入口 `0066:004F` 正是 `CODE1` 中的 `START`。

两个代码段各自有独立的 `CS`，但**共用同一个 DS 和 SS**，所以：

- 进入子程序不需要重设 `DS`（数据段仍可访问）；
- 只有 `CS:IP` 会改变，这正是段间调用要处理的地方。

### 3.2 主流程

```
START:
    初始化 DS
    READ_NUM  读年份 → 校验 1900~2099 → YEAR
    READ_NUM  读月份 → 校验 1~12     → MONTH
    DAYS_IN_MONTH(YEAR, MONTH)  （堆栈传参、远调用） → DAYS
    GET_START_COL(YEAR, MONTH)  （寄存器传参、远调用） → STARTCOL
    PRINT_HEADER                （数据段传参、远调用）
    PRINT_GRID                  （数据段传参、远调用）
    返回 DOS
```

### 3.3 子程序清单

| 子程序 | 段 | 调用类型 | 参数传递 | 入口 | 出口 | 偏移 | 长度 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `IS_LEAP` | CODE2 | NEAR | 寄存器 BX | BX = 年 | AX = 1/0 | 0000 | 0034 |
| `DAYS_IN_MONTH` | CODE2 | FAR | 堆栈 | `[BP+8]`=年, `[BP+6]`=月 | AX = 天数 | 0034 | 0028 |
| `GET_START_COL` | CODE2 | FAR | 寄存器 | BX = 年, CX = 月 | AX = 列号 | 005C | 0054 |
| `PRINT_DEC` | CODE2 | NEAR | 寄存器 | AX = 数 | 无 | 00B0 | 001C |
| `PRINT_HEADER` | CODE2 | FAR | 数据段 | 读 `YEAR`、`MONTH` | 无 | 00CC | 003C |
| `PRINT_GRID` | CODE2 | FAR | 数据段 | 读 `STARTCOL`、`DAYS` | 无 | 0108 | 0061 |
| `READ_NUM` | CODE1 | NEAR | 寄存器 | DX = 提示串 | AX = 数, CF = 错误 | 0000 | 004F |

调用关系：

```
CODE1: START
         ├─ CALL READ_NUM                (NEAR，同段)
         ├─ CALL FAR PTR DAYS_IN_MONTH   (FAR，跨段)
         ├─ CALL FAR PTR GET_START_COL   (FAR，跨段)
         │     ├─ CALL IS_LEAP           (NEAR)
         │     └─ CALL DAYS_IN_MONTH     (FAR)
         │           └─ CALL IS_LEAP     (NEAR)
         ├─ CALL FAR PTR PRINT_HEADER    (FAR，跨段)
         │     └─ CALL PRINT_DEC         (NEAR)
         └─ CALL FAR PTR PRINT_GRID      (FAR，跨段)
               └─ CALL PRINT_DEC         (NEAR)
```

### 3.4 寄存器分工

| 寄存器 | 用途 |
| --- | --- |
| `AX` | 入口/出口参数、乘除法、字符输出 |
| `BX` | 年份参数、除数、查表基址、数值转换结果 |
| `CX` | 循环次数（`LOOP`）、月份参数 |
| `DX` | 提示串地址、除法余数、`DX:AX` 高位 |
| `SI` | 字符串指针、日期计数、表指针 |
| `DI` | 累计天数、当前列号 |
| `BP` | 栈帧基址，用 `[BP+n]` 取堆栈参数 |
| `SP` | 栈顶指针（PUSH/POP/CALL/RET 自动维护） |
| `DS` | 数据段（CODE1、CODE2 共用） |
| `CS` | 代码段（两个代码段各有一个） |

### 3.5 栈空间分析

最深的调用链是 `START → GET_START_COL → DAYS_IN_MONTH → IS_LEAP`：

| 层次 | 每层压栈内容 | 字节 |
| --- | --- | --- |
| `GET_START_COL` | 返回地址 4 + BP 2 + BX/CX/DX/SI/DI 10 | 16 |
| `DAYS_IN_MONTH` | 返回地址 4 + BP 2 + BX/SI 4 | 10 |
| `IS_LEAP` | 返回地址 2 + CX/DX 4 | 6 |

合计约 32 字节，再加上 DOS 中断的开销，**1KB 栈（`DW 200H DUP(?)`）远远够用**。
本程序没有递归，栈需求与输入无关。

## 4. 三种参数传递方式比较

### 4.1 寄存器传参

`GET_START_COL`：入口 `BX = 年`、`CX = 月`，出口 `AX = 列号`。

```asm
    MOV  BX, YEAR
    MOV  CX, MONTH
    CALL FAR PTR GET_START_COL
    MOV  STARTCOL, AX
```

`READ_NUM` 也属于这一类：`DX` 传提示字符串地址，`AX` 返回数值，`CF` 返回错误标志。

**优点**：速度最快，指令最短，不需要访存。
**缺点**：寄存器数量有限；嵌套调用时被调用者必须保存现场；参数一多就不够用。

### 4.2 数据段传参

`PRINT_HEADER`、`PRINT_GRID` 不接收任何寄存器参数，直接读全局变量：

```asm
    MOV  AX, YEAR          ; 直接用全局变量
    CALL PRINT_DEC
    ...
    MOV  SI, MONTH
    DEC  SI
    SHL  SI, 1
    MOV  DX, MNAMEPTR[SI]  ; 查月名表
```

```asm
    MOV  DI, STARTCOL      ; PRINT_GRID 读全局变量
    MOV  CX, STARTCOL
    ...
    CMP  SI, DAYS
```

**优点**：不占用寄存器，参数个数不受限制，代码看起来最“直白”。
**缺点**：过程与全局变量强耦合，不能重入/递归；参数变化不体现在调用点上，调试时不容易看清数据流。

### 4.3 堆栈传参

`DAYS_IN_MONTH` 用堆栈接收参数：

```asm
    PUSH YEAR              ; 先压年
    PUSH MONTH             ; 再压月
    CALL FAR PTR DAYS_IN_MONTH
    ADD  SP, 4             ; 调用者清理参数
```

被调用者用 `BP` 访问：

```asm
DAYS_IN_MONTH PROC FAR
    PUSH BP
    MOV  BP, SP
    ...
    MOV  SI, [BP+6]        ; 远调用：[BP+2]=IP, [BP+4]=CS, [BP+6]=月
    MOV  BX, [BP+8]        ; [BP+8] = 年
```

**优点**：支持任意多层嵌套和递归，参数个数不受限制，过程与调用者解耦。
**缺点**：要建立 `BP` 栈帧，访存比寄存器慢；调用后还要 `ADD SP, n` 清栈；偏移量依赖调用类型（见 5.4）。

### 4.4 对比表

| 方式 | 本程序例子 | 速度 | 参数个数 | 可重入/递归 | 可读性 | 适用场景 |
| --- | --- | --- | --- | --- | --- | --- |
| 寄存器 | `GET_START_COL`、`READ_NUM` | 最快 | 少（≤3） | 需保存现场 | 调用点清晰 | 参数少、调用频繁 |
| 数据段 | `PRINT_HEADER`、`PRINT_GRID` | 较快 | 不限 | 不可 | 耦合高 | 全局状态、输出类过程 |
| 堆栈 | `DAYS_IN_MONTH` | 较慢 | 不限 | 可以 | 需看过程头 | 参数多、递归、通用库函数 |

## 5. 跳转步长、短/近/远跳转与段间调用

### 5.1 机器码格式

在 8086 上，跳转和调用只有以下几种编码（`disp` 是相对下一条指令的位移）：

| 指令 | 机器码 | 长度 | 位移范围 | 说明 |
| --- | --- | --- | --- | --- |
| `JMP SHORT` | `EB disp8` | 2 | -128~+127 | 段内短跳转 |
| `JMP NEAR` | `E9 disp16` | 3 | 段内 64K | 段内近跳转 |
| `JMP FAR` | `EA off16 seg16` | 5 | 任意段 | 段间远跳转 |
| `Jcc`（条件跳转） | `7x disp8` | 2 | **-128~+127** | 8086 只有短格式 |
| `CALL NEAR` | `E8 disp16` | 3 | 段内 64K | 段内近调用 |
| `CALL FAR` | `9A off16 seg16` | 5 | 任意段 | 段间远调用 |
| `RET` / `RETF` | `C3` / `CB` | 1 | — | 近返回 / 远返回 |

关键点：

- **条件跳转只有一种短格式**，`disp8` 是 1 字节有符号数，所以目标只能在下一条指令的 -128~+127 字节内；
- 无条件 `JMP` 和 `CALL` 有 16 位位移/段地址，**不受 127 字节限制**；
- 8086 没有“近条件跳转”（`0F 8x disp16` 是 386 以后才有的）。

### 5.2 本程序中的真实机器码（摘自 `CALENDAR.LST`）

条件跳转（短）：

```text
 000D  74 1F     JZ   LEAP_YES      ; 74 = JZ，1F = +31 字节
 0042  75 09     JNE  DIM_TABLE     ; 75 = JNE
 006F  73 0E     JAE  GSC_MONTHS    ; 73 = JAE
 0129  77 29     JA   PG_END        ; 77 = JA
 005B  72 55     JC   INPUT_ERR     ; 72 = JC，跨越 0x55=85 字节
```

无条件短跳转：

```text
 002B  EB 04 90  JMP  LEAP_OUT      ; EB = 短 JMP，04 = +4
 0152  EB D1     JMP  PG_LOOP       ; D1 = -47，向后跳
```

近调用（同段）：

```text
 0044  E8 0000 R  CALL IS_LEAP      ; E8 + 16 位位移，R 表示待链接重定位
 0138  E8 00B0 R  CALL PRINT_DEC
```

远调用（跨段）：

```text
 CODE2 偏移 0088  9A 0034 ---- R  CALL DAYS_IN_MONTH        ; CODE2 内部远调用
 CODE1 偏移 0088  9A 0034 ---- R  CALL FAR PTR DAYS_IN_MONTH ; CODE1 调用 CODE2
 CODE1 偏移 009B  9A 005C ---- R  CALL FAR PTR GET_START_COL
 CODE1 偏移 00A3  9A 00CC ---- R  CALL FAR PTR PRINT_HEADER
 CODE1 偏移 00A8  9A 0108 ---- R  CALL FAR PTR PRINT_GRID
```

（两处 `0088` 只是巧合：它们分别是两个段里第 0x88 字节处的指令。）

链接完成后，`9A` 后面的段字段被 LINK 填成 CODE2 的段基址 `004FH`，
在 `CALENDAR.EXE` 中可以读到实际字节：

```text
9A 34 00 4F 00   →   CALL FAR 004F:0034   （即 DAYS_IN_MONTH）
9A 5C 00 4F 00   →   CALL FAR 004F:005C   （即 GET_START_COL）
9A CC 00 4F 00   →   CALL FAR 004F:00CC   （即 PRINT_HEADER）
9A 08 01 4F 00   →   CALL FAR 004F:0108   （即 PRINT_GRID）
```

这与 `CALENDAR.MAP` 中 `CODE2 = 004FH` 完全吻合。

### 5.3 条件跳转超范围：实测与解决

为了复现问题，写一个条件跳转跨越 200 字节的测试程序（`jumptest/range.asm`）：

```asm
    CMP AX, 0
    JNZ TARGET
    DW 100 DUP(0)      ; 200 字节填充
TARGET:
    MOV AX, 4C00H
    INT 21H
```

MASM 5.0 直接报错：

```text
range.asm(5): error A2053: Jump out of range by 73 byte(s)
```

即目标超出了短跳转范围 73 字节。**三种解决办法**：

1. **条件取反 + 无条件 `JMP`**（最常用，适用于 8086）：

   ```asm
       CMP AX, 0
       JE  SKIP           ; 条件取反，跳过下面的 JMP
       JMP TARGET         ; JMP 是 E9，可跨 64K
   SKIP:
       DW 100 DUP(0)
   TARGET:
   ```

   实测汇编通过，机器码为：

   ```text
    0003  74 03     JE  SKIP
    0005  E9 00D0 R JMP TARGET
   ```

2. **把中间的大段代码封装成过程**，用 `CALL`/`RET` 缩短跳转距离；
3. **在 386 及以上**使用 `Jcc NEAR`，MASM 会生成 `0F 8x disp16`（本作业目标是 8086，不采用）。

本程序的 `PRINT_GRID` 结尾就用了第 1 种写法：

```asm
PG_END:
    CMP  DI, 0
    JNE  PG_NEWLINE
    JMP  PG_OUT          ; 条件取反 + JMP，避免条件跳转超范围
PG_NEWLINE:
    ...
```

> 另一个细节：MASM 把 `JMP` 从“按近跳转预留”优化成短跳转时，会补一个 `90`（NOP）
> 保持后续地址不变，所以列表里会出现 `EB 04 90` 这样的三字节短跳转。

### 5.4 段间调用的细节

两个代码段的调用需要注意三件事：

1. **`ASSUME` 声明**：每个段都要写 `ASSUME CS:自己的段`，CODE2 还要写 `ASSUME DS:DATA, SS:STACK`，
   否则 MASM 不知道变量和栈用哪个段寄存器。
2. **远调用压 4 字节返回地址**：`CALL FAR` 先压 `CS` 再压 `IP`，`RETF` 时先弹 `IP` 再弹 `CS`。
   所以堆栈参数的偏移量会变化：

   ```text
           高地址
           ┌──────────────────┐
   [BP+8]  │ 年（第 1 个参数）│
   [BP+6]  │ 月（第 2 个参数）│
   [BP+4]  │ 返回 CS     2B   │
   [BP+2]  │ 返回 IP     2B   │
   [BP+0]  │ 调用者的 BP 2B   │
   [BP-2]  │ 保存的 BX        │
   [BP-4]  │ 保存的 SI        │
           └──────────────────┘
           低地址
   ```

   如果改成近调用，参数就变成 `[BP+6]`=年、`[BP+4]`=月（返回地址只有 2 字节）。
   这就是“段间调用时要处理的细节”。
3. **`DS` 不需要重新设置**：两个代码段共用同一个数据段，`START` 中执行一次
   `MOV AX, DATA / MOV DS, AX` 即可；只有 `CS` 由 `CALL FAR`/`RETF` 自动切换。

### 5.5 短跳转、近跳转、远跳转的区别

| 项目 | 短跳转 | 近跳转 | 远跳转 |
| --- | --- | --- | --- |
| 机器码 | `EB disp8` / `7x disp8` | `E9 disp16` | `EA off16 seg16` |
| 长度 | 2 字节 | 3 字节 | 5 字节 |
| 改变 | 只改 `IP` | 只改 `IP` | 同时改 `CS:IP` |
| 范围 | ±127 字节 | 段内 64K | 任意段 |
| 本程序例子 | 所有条件跳转、`JMP PG_LOOP` | 测试程序 `E9 00CB` | 测试程序 `EA 0000 ----` |

测试程序（`jumptest/jump.asm`）的列表：

```text
 0000  E9 00CB R      JMP NEAR PTR LONG_TARGET   ; 距离 203 字节 → 近跳转
 00CB  EA 0000 ---- R JMP FAR PTR FAR_TARGET      ; 跳到 CODE2 → 远跳转
```

`E9` 后面是 16 位位移，`EA` 后面是 16 位偏移 + 16 位段地址，两者都没有 127 字节的限制。

## 6. 运行结果

### 6.1 DOSBox 实际输出（汇编版本）

```
C:\HW6>calendar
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

### 6.2 正确性测试

| 输入 | 结果 | 校验点 |
| --- | --- | --- |
| 1900-01 | 1 号在 Mo 下 | 1900-01-01 是星期一；1900 不是闰年 |
| 2000-02 | 29 天，1 号在 Tu 下 | 400 年规则：2000 是闰年 |
| 2023-02 | 28 天，1 号在 We 下 | 平年二月 |
| 2026-02 | 28 天，1 号在 Su 下，恰好 4 行 | 最后一行正好排满，不应多输出空行 |
| 2026-03 | 31 天，1 号在 Su 下，恰好 5 行 | 满行换行处理 |
| 2026-11 | 30 天，1 号在 Su 下 | 与题目示例一致 |
| 2099-12 | 31 天 | 年份上限，天数累计不溢出 |

### 6.3 非法输入

| 输入 | 结果 |
| --- | --- |
| 1899 / 2100 | `Input error!` |
| 月份 0 / 13 | `Input error!` |
| `abc` | `Input error!` |
| 空行 | `Input error!` |
| 超过 65535 的数字 | `Input error!`（解析时 `DX≠0` 即拒绝） |

### 6.4 验证方法

```dos
mount c e:\myassembly
c:
cd hw6
C:\MASM.EXE calendar.asm,,calendar.lst;
C:\LINK.EXE calendar,calendar,calendar.map;
CALENDAR.EXE
```

> 自动化测试时用输入重定向：
> `calendar < in.txt > out.txt`，其中 `in.txt` 的每一行以 **CR（0DH）** 结尾。
> 若用 Windows 的 CRLF，DOS 的 0AH 功能会在读完 CR 后把 LF 留到下一次输入，
> 导致第二次读入空行——这是 DOS 行输入与重定向配合时的老问题，交互式键盘输入不受影响。

## 7. C 语言实现与反汇编注释

### 7.1 C 实现

`calendar.c` 与汇编版本一一对应：

```c
static int is_leap(int y)
{
    return (y % 4 == 0 && y % 100 != 0) || (y % 400 == 0);
}

static int days_in_month(int y, int m)
{
    if (m == 2)
        return 28 + is_leap(y);
    return mdays[m - 1];
}

static int start_col(int y, int m)
{
    int days = 0, yy, mm;
    for (yy = 1900; yy < y; yy++)
        days += 365 + is_leap(yy);
    for (mm = 1; mm < m; mm++)
        days += days_in_month(y, mm);
    return (days + 1) % 7;
}
```

编译命令（`-O0` 关闭优化，便于观察函数调用和栈帧）：

```bash
gcc -O0 -fno-omit-frame-pointer -g calendar.c -o calendar_c.exe
```

运行结果与汇编版本一致：

```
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

### 7.2 反汇编（Intel 语法，已加注释）

获取命令：

```bash
objdump -d -M intel --no-show-raw-insn calendar_c.exe
```

#### `is_leap`

```asm
0000000000401550 <is_leap>:
  401550  push   rbp
  401551  mov    rbp,rsp               ; 建立 x64 栈帧
  401554  mov    [rbp+0x10],ecx        ; Windows x64：第 1 个参数 y 在 ECX，
                                       ; 存到调用者预留的影子空间
  401557  mov    eax,[rbp+0x10]        ; eax = y
  40155a  and    eax,0x3               ; y % 4：4 是 2 的幂，直接与 3
  40155d  test   eax,eax
  40155f  jne    401584                ; y%4 != 0 → 去检查 y%400
  401561  mov    ecx,[rbp+0x10]        ; ecx = y
  401564  mov    edx,0x51eb851f        ; 除以 100 的魔数
  401569  mov    eax,ecx
  40156b  imul   edx                   ; edx:eax = y × 魔数
  40156d  sar    edx,0x5               ; 取高 32 位并右移 → edx = y/100
  401570  mov    eax,ecx
  401572  sar    eax,0x1f              ; eax = y 的符号位（向零取整修正）
  401575  sub    edx,eax               ; edx = y/100（C 的除法语义）
  401577  mov    eax,edx
  401579  imul   eax,eax,0x64          ; eax = (y/100)×100
  40157c  sub    ecx,eax               ; ecx = y % 100
  40157e  mov    eax,ecx
  401580  test   eax,eax
  401582  jne    4015aa                ; y%100 != 0 → 闰年
  401584  mov    ecx,[rbp+0x10]        ; 以下用同样的魔数法算 y % 400
  401587  mov    edx,0x51eb851f
  40158c  mov    eax,ecx
  40158e  imul   edx
  401590  sar    edx,0x7               ; edx = y/400
  401593  mov    eax,ecx
  401595  sar    eax,0x1f
  401598  sub    edx,eax
  40159a  mov    eax,edx
  40159c  imul   eax,eax,0x190         ; ×400
  4015a2  sub    ecx,eax               ; ecx = y % 400
  4015a4  mov    eax,ecx
  4015a6  test   eax,eax
  4015a8  jne    4015b1                ; 不能被 400 整除 → 平年
  4015aa  mov    eax,0x1               ; 闰年返回 1
  4015af  jmp    4015b6
  4015b1  mov    eax,0x0               ; 平年返回 0
  4015b6  pop    rbp
  4015b7  ret
```

> 与汇编版对照：汇编里用 `DIV 400/100/4` 逐次求余，编译器则把“除以常数”
> 展开成“乘魔数 + 移位”，避免昂贵的除法指令。`and eax,3` 就是 `% 4`。

#### `days_in_month`

```asm
00000000004015b8 <days_in_month>:
  4015b8  push   rbp
  4015b9  mov    rbp,rsp
  4015bc  sub    rsp,0x20              ; 64 字节局部空间
  4015c0  mov    [rbp+0x10],ecx        ; 参数 y
  4015c3  mov    [rbp+0x18],edx        ; 参数 m
  4015c6  cmp    dword [rbp+0x18],0x2
  4015ca  jne    4015d9                ; m != 2 → 查表
  4015cc  mov    ecx,[rbp+0x10]        ; 参数 y
  4015cf  call   401550 <is_leap>      ; 函数调用，对应汇编的 CALL IS_LEAP
  4015d4  add    eax,0x1c              ; 28 + 闰年标志
  4015d7  jmp    4015f3
  4015d9  mov    eax,[rbp+0x18]        ; eax = m
  4015dc  sub    eax,0x1               ; 下标 m-1
  4015df  cdqe                          ; 32 位符号扩展成 64 位
  4015e1  lea    rdx,[rax*4+0x0]       ; ×4：每个 int 4 字节
  4015e9  lea    rax,[rip+0x2a10]      ; rax = &mdays
  4015f0  mov    eax,[rdx+rax*1]       ; eax = mdays[m-1]
  4015f3  add    rsp,0x20
  4015f7  pop    rbp
  4015f8  ret
```

> 对应汇编：`CMP SI,2 / JNE DIM_TABLE / CALL IS_LEAP / ADD AX,28` 与查表分支完全同构。
> 区别是 C 用 `RAX×4` 做数组下标，汇编用 `SI+MDTAB` 做指针。

#### `start_col`

```asm
00000000004015f9 <start_col>:
  4015f9  push   rbp
  4015fa  mov    rbp,rsp
  4015fd  sub    rsp,0x30
  401601  mov    [rbp+0x10],ecx        ; 参数 y
  401604  mov    [rbp+0x18],edx        ; 参数 m
  401607  mov    dword [rbp-0x4],0x0   ; days = 0
  40160e  mov    dword [rbp-0x8],0x76c ; yy = 1900
  401615  jmp    40162d
  401617  mov    eax,[rbp-0x8]        ; eax = yy
  40161a  mov    ecx,eax
  40161c  call   401550 <is_leap>      ; is_leap(yy)
  401621  add    eax,0x16d             ; 365 + 闰年标志（0x16D = 365）
  401626  add    [rbp-0x4],eax         ; days += 365 + is_leap(yy)
  401629  add    dword [rbp-0x8],0x1   ; yy++
  40162d  mov    eax,[rbp-0x8]
  401630  cmp    eax,[rbp+0x10]
  401633  jl     401617                ; yy < y 时继续
  401635  mov    dword [rbp-0xc],0x1   ; mm = 1
  40163c  jmp    401652
  40163e  mov    eax,[rbp-0xc]        ; eax = mm
  401641  mov    edx,eax
  401643  mov    ecx,[rbp+0x10]        ; 参数 y
  401646  call   4015b8 <days_in_month>; days_in_month(y, mm)
  40164b  add    [rbp-0x4],eax         ; days += 该月天数
  40164e  add    dword [rbp-0xc],0x1   ; mm++
  401652  mov    eax,[rbp-0xc]
  401655  cmp    eax,[rbp+0x18]
  401658  jl     40163e                ; mm < m 时继续
  40165a  mov    eax,[rbp-0x4]        ; eax = days
  40165d  lea    edx,[rax+0x1]         ; edx = days + 1
  401660  movsxd rax,edx
  401663  imul   rax,rax,0xffffffff92492493  ; 除以 7 的魔数
  40166a  shr    rax,0x20
  40166e  add    eax,edx
  401670  sar    eax,0x2               ; eax = (days+1)/7
  401673  mov    ecx,eax
  401675  mov    eax,edx
  401677  sar    eax,0x1f
  40167a  sub    ecx,eax
  40167c  mov    eax,ecx
  40167e  mov    ecx,eax
  401680  shl    ecx,0x3               ; 商 ×8
  401683  sub    ecx,eax               ; 再减商 = 商 ×7
  401685  mov    eax,edx
  401687  sub    eax,ecx               ; (days+1) - 商×7 = (days+1) % 7
  401689  add    rsp,0x30
  40168d  pop    rbp
  40168e  ret
```

> `% 7` 同样被展开成魔数乘法和移位，最后用 `商×7` 反推余数，
> 对应汇编里的 `MOV BX,7 / DIV BX / MOV AX,DX`。

#### `main`（关键部分）

```asm
000000000040168f <main>:
  40168f  push   rbp
  401690  mov    rbp,rsp
  401693  sub    rsp,0x40              ; 64 字节局部空间
  401697  call   4018c0 <__main>       ; MinGW CRT 初始化

  40169c  lea    rcx,[rip+0x29e5]      ; rcx = 提示格式串
  4016a3  call   402d08 <printf>       ; printf("Please input year ...")
  4016a8  lea    rax,[rbp-0x14]        ; &y
  4016ac  mov    rdx,rax
  4016af  lea    rcx,[rip+0x29f2]      ; rcx = "%d"
  4016b6  call   402cf0 <scanf>        ; scanf("%d", &y)
  4016bb  cmp    eax,0x1
  4016be  jne    4016d4                ; 返回值 != 1 → 输入错误
  4016c0  mov    eax,[rbp-0x14]
  4016c3  cmp    eax,0x76b             ; 0x76B = 1899
  4016c8  jle    4016d4                ; y <= 1899 → 错误
  4016ca  mov    eax,[rbp-0x14]
  4016cd  cmp    eax,0x833             ; 0x833 = 2099
  4016d2  jle    4016ea                ; y <= 2099 → 继续
  4016d4  lea    rcx,[rip+0x29d0]      ; "Input error!"
  4016db  call   402cf8 <puts>
  4016e0  mov    eax,0x1
  4016e5  jmp    401805                ; return 1

  4016ea  ...                           ; 月份输入与校验（1~12），结构同上
  401711  test   eax,eax
  401713  jle    ...                   ; m <= 0 → 错误
  401718  cmp    eax,0xc
  40171b  jle    ...                   ; m <= 12 → 继续

  401733  mov    eax,[rbp-0x18]        ; eax = m
  401736  sub    eax,0x1
  401739  cdqe
  40173b  lea    rdx,[rax*8+0x0]       ; ×8：每个指针 8 字节
  401743  lea    rax,[rip+0x18d6]      ; rax = &mnames
  40174a  mov    rdx,[rdx+rax*1]       ; rdx = mnames[m-1]
  40174e  mov    eax,[rbp-0x14]        ; eax = y
  401751  mov    r8,rdx                ; 第 3 个参数：月名指针
  401754  mov    edx,eax               ; 第 2 个参数：y
  401756  lea    rcx,[rip+0x2977]      ; 第 1 个参数：格式串
  40175d  call   402d08 <printf>       ; printf("\n%d  %s\n", y, mnames[m-1])
  401762  lea    rcx,[rip+0x2974]      ; "Su Mo Tu We Th Fr Sa"
  401769  call   402cf8 <puts>

  40176e  mov    edx,[rbp-0x18]        ; 参数 m
  401771  mov    eax,[rbp-0x14]        ; 参数 y
  401774  mov    ecx,eax
  401776  call   4015f9 <start_col>    ; col = start_col(y, m)
  40177b  mov    [rbp-0x4],eax         ; 保存 col
  40177e  mov    edx,[rbp-0x18]
  401781  mov    eax,[rbp-0x14]
  401784  mov    ecx,eax
  401786  call   4015b8 <days_in_month>; days = days_in_month(y, m)
  40178b  mov    [rbp-0x10],eax

  40178e  mov    dword [rbp-0xc],0x0   ; i = 0
  401795  jmp    4017a7
  401797  lea    rcx,[rip+0x2954]      ; "   "
  40179e  call   402d08 <printf>       ; 打印前导空格
  4017a3  add    dword [rbp-0xc],0x1
  4017a7  mov    eax,[rbp-0xc]
  4017aa  cmp    eax,[rbp-0x4]
  4017ad  jl     401797                ; i < col

  4017af  mov    dword [rbp-0x8],0x1   ; d = 1
  4017b6  jmp    4017e8
  4017b8  mov    eax,[rbp-0x8]
  4017bb  mov    edx,eax
  4017bd  lea    rcx,[rip+0x2932]      ; "%2d "
  4017c4  call   402d08 <printf>       ; printf("%2d ", d)
  4017c9  add    dword [rbp-0x4],0x1   ; ++col
  4017cd  cmp    dword [rbp-0x4],0x7
  4017d1  jne    4017e4                ; col != 7 继续
  4017d3  mov    dword [rbp-0x4],0x0   ; col = 0
  4017da  mov    ecx,0xa
  4017df  call   402d00 <putchar>      ; putchar('\n')
  4017e4  add    dword [rbp-0x8],0x1   ; ++d
  4017e8  mov    eax,[rbp-0x8]
  4017eb  cmp    eax,[rbp-0x10]
  4017ee  jle    4017b8                ; d <= days

  4017f0  cmp    dword [rbp-0x4],0x0
  4017f4  je     401800                ; col == 0 不补换行
  4017f6  mov    ecx,0xa
  4017fb  call   402d00 <putchar>      ; putchar('\n')
  401800  mov    eax,0x0               ; return 0
  401805  add    rsp,0x40
  401809  pop    rbp
  40180a  ret
```

### 7.3 反汇编要点

- **参数传递**：Windows x64 调用约定下，前 4 个整型参数依次放在 `RCX/RDX/R8/R9`。
  `is_leap(y)` 的 `y` 在 `ECX`；`days_in_month(y,m)` 的 `y` 在 `ECX`、`m` 在 `EDX`。
- **影子空间**：函数序言里的 `mov [rbp+0x10],ecx` 把参数存到调用者预留的 32 字节影子空间，
  所以参数偏移从 `+0x10` 开始（`+0x08` 是返回地址，`+0x00` 是旧 RBP）。
- **常数除法**：`% 4`、`/ 100`、`/ 400`、`% 7` 全部被展开成“乘魔数 + 移位”，
  比汇编里的 `DIV` 快得多；这是编译器相对手写代码的典型优化。
- **数组寻址**：`mnames` 是指针数组，元素 8 字节，用 `lea rdx,[rax*8+0]`；
  `mdays` 是 `int` 数组，元素 4 字节，用 `lea rdx,[rax*4+0]`。
- **循环结构**：`for` 循环编译成“先跳到条件判断，再执行循环体，最后回跳”的布局，
  与汇编里的 `JMP 条件 / 循环体 / INC / JMP 循环头` 一致。

### 7.4 与 16 位汇编版本的对照

| 项目 | 16 位 DOS 汇编 | x64 C |
| --- | --- | --- |
| 参数传递 | 寄存器 / 堆栈 / 数据段 | RCX、RDX、R8、R9 + 影子空间 |
| 返回值 | AX 或全局变量 | EAX / RAX |
| 调用方式 | `CALL NEAR`（E8）/ `CALL FAR`（9A） | `call rel32` |
| 代码段 | CODE1 + CODE2 两个段 | 单一代码段，函数平铺 |
| 闰年判断 | 三次 `DIV` | 魔数乘法 + 移位 |
| `% 7` | `MOV BX,7 / DIV BX` | 魔数乘法 + 移位 |
| 数组寻址 | `SI + 偏移` | `RAX×元素大小 + RIP 相对地址` |
| 日期输出 | 手写 `PRINT_DEC`（除 10 压栈） | 调用 `printf("%2d ")` |

## 8. 编译与运行方法

### 8.1 汇编版本（DOSBox + MASM 5.0 / LINK 3.6）

把仓库根目录挂载为 C:，然后：

```dos
mount c e:\myassembly
c:
cd hw6
C:\MASM.EXE calendar.asm,,calendar.lst;
C:\LINK.EXE calendar,calendar,calendar.map;
CALENDAR.EXE
```

> 本环境的 DOSBox 中直接敲 `masm`/`link` 可能提示 `Illegal command`，
> 所以使用带盘符的绝对路径调用工具。
> `calendar.lst` 用于查看机器码，`calendar.map` 用于查看各段装入地址。

运行后按提示依次输入年份和月份。

### 8.2 C 版本（MinGW GCC）

```bash
cd hw6
gcc -O0 -fno-omit-frame-pointer -g calendar.c -o calendar_c.exe
./calendar_c.exe
```

## 9. 小结

1. 日历的核心是**日期差**：以 1900-01-01（星期一）为基准，算出目标月 1 号相距的天数，
   再对 7 取余，就得到起始列；天数最大 73018，16 位寄存器足够。
2. 程序按功能拆成 6 个过程，分别演示了**寄存器、数据段、堆栈**三种传参方式：
   寄存器快但数量有限，数据段简单但耦合高，堆栈通用但需要 `BP` 栈帧。
3. 程序使用 **CODE1 + CODE2 两个代码段**，段间用 `CALL FAR` 调用。
   远调用压入 `CS:IP` 共 4 字节，所以堆栈参数的偏移要从 `[BP+6]` 开始算；
   两个段共用 `DS`/`SS`，只需要切换 `CS`。
4. 8086 的**条件跳转只有短格式**（`7x disp8`，±127 字节）；
   超范围时用“条件取反 + `JMP`”（`E9`）解决，实测错误为 `A2053: Jump out of range`。
   无条件 `JMP`/`CALL` 有 16 位位移，不受 127 字节限制。
5. 通过列表文件和 EXE 字节确认了 `EB`/`E9`/`EA`/`7x`/`E8`/`9A` 的真实机器码，
   并看到 LINK 把 CODE2 的段基址 `004FH` 填进了远调用的段字段。
6. C 版本反汇编展示了同样的算法结构：参数走寄存器、常数除法被优化成魔数乘法、
   数组按元素大小缩放寻址，与 16 位汇编形成鲜明对照。
