# 8086 字符贪吃蛇

从 S01 的一个字符，到 S11 的完整游戏。每个编号都有一份完整的 MASM 源码和一个独立的 16 位 DOS EXE。可以直接玩 S11，也可以按顺序阅读、修改和测试各阶段。

## 在 Windows 上运行

1. 从 [DOSBox 官网](https://www.dosbox.com/download.php?main=1) 下载并安装 Windows 版 DOSBox（如 DOSBox 0.74），或使用 winget 安装：`winget install DOSBox.DOSBox`。安装后从开始菜单启动 DOSBox（常见安装路径为 `C:\Program Files (x86)\DOSBox-0.74\DOSBox.exe`）。
2. 在 DOSBox 窗口中逐行输入以下命令。如果项目位于其他路径，请替换为本机实际的 `final_project` 目录；路径含空格时保留双引号。

   ```dos
   mount c "E:\myassembly\final_project"
   c:
   S11
   ```

   如果已在 DOSBox 配置文件（`%LOCALAPPDATA%\DOSBox\dosbox-0.74.conf` 的 `[autoexec]` 段）中将上级目录 `E:\myassembly` 挂载为 `D:`，也可以直接进入子目录运行（因 `final_project` 超过 DOS 8.3 短文件名限制，在 DOS 中显示为 `FINAL_~1`）：

   ```dos
   d:
   cd FINAL_~1
   S11
   ```

3. 操作方式：按 **1 / 2 / 3** 选择简单、普通、困难。用 **方向键或 WASD** 转向，吃到红色星号 `*` 得 1 分。撞墙或撞到自己后按 **R** 回到难度选择，按 **Esc** 退出并返回 DOS 提示符。运行其他阶段时，把命令中的 `S11` 换成 `S01` 至 `S10` 即可。

## 在 Mac 上运行

1. 在 macOS 终端运行 `brew install --cask dosbox`，随后打开 DOSBox。经典 DOSBox 的 Homebrew 版本是 Intel 应用，Apple Silicon 机型需要 Rosetta 2。
2. 在 DOSBox 窗口中逐行输入以下命令。路径中的双引号可以保留。

   ```dos
   mount c "/Users/lyw/Desktop/code/assembly_homework/final_project"
   c:
   S11
   ```

3. 操作方式同上（按 **1 / 2 / 3** 选难度，**方向键 / WASD** 转向，结束后按 **R** 重开，**Esc** 退出）。

参考资料：[DOSBox 官方下载](https://www.dosbox.com/download.php?main=1) · [Homebrew 的 DOSBox 安装说明](https://formulae.brew.sh/cask/dosbox) · [DOSBox 的 MOUNT 命令](https://www.dosbox.com/wiki/MOUNT)

## 使用 MASM 5.0 重新编译

将课程提供的 DOS 版 `MASM.EXE` 和 `LINK.EXE` 放在 DOSBox 能访问的目录。若工具与源码位于同一目录，直接运行下列命令；若工具单独挂载在 `T:` 盘根目录（例如本仓库中 `MASM.EXE` 与 `LINK.EXE` 位于上级目录 `E:\myassembly`），先设置搜索路径 `PATH T:\;Z:\`。

在 Windows 下按本仓库默认目录结构重新编译并运行 `S11` 的完整命令如下（编译 `S01` 至 `S10` 只需替换编号）：

```dos
mount c "E:\myassembly\final_project"
mount t "E:\myassembly"
PATH T:\;Z:\
c:
BUILD S11
S11
```

如果工具与源码位于同一挂载目录，可直接执行：

```dos
BUILD S11
S11
```

BUILD.BAT 将指定 ASM 汇编为 OBJ，再链接成同名 EXE。手动执行的等价命令如下。分号用于接受后续默认选项。

```dos
MASM S11.ASM;
LINK S11.OBJ;
```

## 逐阶段验收

| 程序 | 本阶段读哪里 | 运行后怎样检查 |
| --- | --- | --- |
| S01 | `put_cell` 与 B800h 显存 | 第 12 行、第 40 列出现黄色 @（坐标从 0 开始）。按任意键退出。 |
| S02 | `border_h` 和 `border_v` 两个循环 | 青色 # 围出封闭矩形，内部空白。按任意键退出。 |
| S03 | `int 16h`、`direction` | 静置时 @ 停在原处。点按方向键移动一格，走出边界会从对侧出现。Esc 退出。 |
| S04 | `poll_key` 和 `check_time` | 松开键盘，@ 仍会向右移动；按上键后持续向上移动。 |
| S05 | `body`、`draw_body` | 静态显示 ooo@。在数组中修改一个坐标，重新编译后观察对应字符的位置。任意键退出。 |
| S06 | `shift_body` | 四节蛇一起移动。转向后，蛇身依次经过蛇头的拐点，长度保持为 4。 |
| S07 | `spawn_food` | 出现红色 *，初始位置在边界内且避开蛇身。经过它会换位置，蛇长保持为 4。 |
| S08 | `drop_tail`、`shift_body` | 吃到 * 的这一步保留旧蛇尾，四节变为五节；下一步恢复正常移尾。 |
| S09 | `test_body`、`hit` | 直行撞墙后画面停止，左上方显示红色 X。另开一局，吃一颗后连续转弯绕小方块可测试自撞。任意键退出结束画面。 |
| S10 | `show_score`、`result_key` | 初始分数为 0，每颗食物加 1 分。结束后按 R，确认分数归零、蛇长恢复为 4。 |
| S11 | `choose_level`、`pace` | 分别选择 1、2、3，检查移动速度逐档加快。游戏中显示当前难度、分数和操作提示。 |

S05 是单独观察数组布局的静态实验。S06 将这个数组接入 S04 的定时循环。S03、S04、S06 至 S08 允许穿过边界，便于反复调试移动；S09 开始启用碰撞判定。

## 从 C 数组理解蛇身移动

`body` 的每个元素占一个字。高字节是行，低字节是列，例如 `0C28h` 表示第 12 行、第 40 列。`body[0]` 是蛇头，`body[2]` 是第二节。MASM 方括号内的数是**字节偏移**。显示时，`put_cell` 将坐标换算为 `2 × (行 × 80 + 列)`，并把字符和颜色写入彩色文本显存。

每一步先计算新蛇头。常规移动时，先擦旧尾，再从尾向头执行相当于 C 的 `body[i] = body[i - 1]`，最后写入新头。吃到食物时多保留一个尾部元素。碰撞检测也遵循这条规则：常规移动允许进入本步即将腾出的旧尾格。每一帧的转向都以实际走过的上一步为准，避免连续快速按键导致原地掉头。

棋盘内部有 40 × 16 格，增长阶段的数组预留 640 个位置。食物生成先选伪随机起点，若该格已被占用，就顺序寻找下一个空格。填满棋盘后结束本局。难度对应每步等待 5、3、1 个 BIOS 时钟滴答，约为 275、165、55 毫秒。

## 验证环境

- **Windows + DOSBox 0.74 实测**：在 Windows 环境下使用 DOSBox 0.74 与课程提供的 DOS 版 Microsoft Macro Assembler 5.00（`MASM.EXE`）和 Microsoft Overlay Linker 3.60（`LINK.EXE`），通过 `BUILD.BAT` 重新汇编并链接 `S01.ASM` 至 `S11.ASM`，全部 11 个阶段均以 `0 Warning Errors`、`0 Severe Errors` 生成当前随附的 16 位 DOS EXE。
- **DOSBox 逐阶段运行测试**：在 DOSBox 0.74 中逐一启动并操作 `S01.EXE` 至 `S11.EXE`，实测验证了各阶段的显存绘制、边框、按键转向（方向键与 WASD）、自动移动、蛇身队列移位、食物生成、吃食增长与计分、撞墙结束、按 `R` 重开、三档难度速度切换，以及按 `Esc` / 任意键正常通过 `INT 21h / 4C00h` 退出并返回 DOS 提示符。
- **QEMU 实模式历史测试**：此前亦在 QEMU 实模式环境用测试加载器验证过 11 个阶段的主要显示、吃食增长、计分、自撞、撞墙、重开与难度菜单逻辑。
