@echo off
if "%1"=="" goto usage
if not exist %1.ASM goto missing
MASM %1.ASM;
if errorlevel 1 goto failed
LINK %1.OBJ;
if errorlevel 1 goto failed
echo Built %1.EXE
goto done
:usage
echo Usage: BUILD S01 through BUILD S11
goto done
:missing
echo Source file not found.
goto done
:failed
echo Build failed. Check the assembler or linker output.
:done
