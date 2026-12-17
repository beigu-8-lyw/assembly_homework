# 作业 9　BIOS 键盘回显与溢出中断

在 DOSBox 中挂载仓库根目录，分别运行两个程序。其他电脑请替换路径。

```dos
mount c "/Users/lyw/Desktop/code/assembly_homework"
c:
cd hw9
keyboard
overflow
```

KEYBOARD 退出后再输入 OVERFLOW。要重新编译两个汇编程序，请将 MASM 5.0 和 LINK 所在目录加入 DOS 的 PATH，运行 BUILD.BAT。

## 课堂作业　KEYBOARD

输入字符检查回显，回车换行，单独按左 Shift 或右 Shift 退出。方向键等没有 ASCII 字符的按键会被忽略。

INT 16h 的 02h 功能读取左右 Shift 状态，01h 检查键盘缓冲区，有字符才用 00h 取出。这样即使只按 Shift，程序也能检测到。INT 10h 的 0Eh 功能负责显示。

DOS 的 INT 21h 提供文件、设备和进程等服务，处理控制台输入输出时可通过设备驱动使用 BIOS。这里直接调用 BIOS，退出时用 RETF 返回 DOS 程序段前缀 PSP 的首地址，执行其中的 INT 20h。键盘程序全程不调用 INT 21h。

## 溢出中断　OVERFLOW 与 CHECK

overflow.asm 是独立的 8086 版本。check.c 是题目要求的 16 位 C 内联汇编版本。在装有 Turbo C++ for DOS、TASM 和 TLINK 的环境中另行编译运行，需配置好头文件和库路径。

```dos
tcc -ms -B check.c
check
```

两版均以 16 位有符号数测试，ADD 后立即执行 INTO。OF 为 1 时 CPU 调用 4 号中断服务程序，记录错误，返回后再报告。原向量在输出前恢复。汇编版在关中断期间直接更换向量，C 版通过 getvect 和 setvect 保存及恢复向量。请在 DOS 实模式环境运行。

| 运算 | CF | OF | 预期 |
| --- | --- | --- | --- |
| 100 + 23 | 0 | 0 | 正常，结果 123 |
| 32767 + 1 | 0 | 1 | 正溢出 |
| -32768 + (-1) | 1 | 1 | 负溢出 |

实模式中每个向量占 4 字节，4 号向量从 0000:0010h 开始。CPU 保存 FLAGS、CS、IP，转入服务程序，IRET 恢复现场。DIV 的除数为零或商超出目标范围时触发 0 号中断，与这里的 INTO 机制不同。
