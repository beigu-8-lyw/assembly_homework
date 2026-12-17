@echo off
masm main.asm;
if errorlevel 1 goto done
masm calc.asm;
if errorlevel 1 goto done
masm print.asm;
if errorlevel 1 goto done
link main+calc+print,hw8;
:done
