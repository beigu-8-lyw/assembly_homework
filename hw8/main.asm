; 作业 8：按年份整理公司数据，再从 TABLE 段显示
.8086
STACKS SEGMENT STACK
    DW 128 DUP (?)
STACKS ENDS

DATA SEGMENT PUBLIC 'DATA'
    PUBLIC years, income, staff
    years DB '1975','1976','1977','1978','1979','1980','1981'
          DB '1982','1983','1984','1985','1986','1987','1988'
          DB '1989','1990','1991','1992','1993','1994','1995'
    income DD 16,22,382,1356,2390,8000,16000,24486,50065,97479,140417
           DD 197514,345980,590827,803530,1183000,1843000,2759000
           DD 3753000,4649000,5937000
    staff DW 3,7,9,13,28,38,130,220,476,778,1001,1442,2258,2793
          DW 4037,5635,8226,11542,14430,15257,17800
DATA ENDS

TABLE SEGMENT
    DB 21 DUP ('year summ ne ?? ')
TABLE ENDS

CODE SEGMENT PUBLIC 'CODE'
    ASSUME CS:CODE, DS:DATA, ES:TABLE
    EXTRN build_table:NEAR, show_table:NEAR
start:
    mov ax, DATA
    mov ds, ax
    mov ax, TABLE
    mov es, ax
    call build_table
    call show_table
    mov ax, 4C00h
    int 21h
CODE ENDS
END start
