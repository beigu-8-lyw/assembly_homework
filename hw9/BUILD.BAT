@echo off
masm keyboard.asm;
if errorlevel 1 goto done
link keyboard;
if errorlevel 1 goto done
masm overflow.asm;
if errorlevel 1 goto done
link overflow;
:done
