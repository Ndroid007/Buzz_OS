ORG 0x7C00
BITS 16

; Bootloader code starts here
main:
    MOV ax, 0
    MOV ds, ax
    MOV es, ax
    MOV ss, ax

    MOV sp, 0x7C00
    MOV si, os_boot_msg
    CALL print
    HLT

halt:
    JMP halt

print: 
    ; # Print subrout/func #############################
    ; 
    ; INPUT :-
    ;   si = pointer to Message to print
    ;
    ; OUTPUT:-
    ;   - Message will be printed on screen
    ;
    ;######################################
    PUSH si
    PUSH ax
    PUSH bx

    print_loop:
        LODSB
        OR al, al
        JZ done_print

        MOV ah, 0x0E
        MOV bh, 0
        INT 0x10
        
        JMP print_loop

    done_print:
    pop bx
    pop ax
    pop si
    RET
;######################################


os_boot_msg: DB 'OS HAS BOOTED KERNEL', 0x0D, 0x0A, 0

TIMES 510 - ($ - $$) DB 0
DW 0AA55h
