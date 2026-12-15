ORG 0x7C00
BITS 16

start:
    JMP SHORT main
    NOP
;#####################################################
; BIOS Parameter Block (BPB)
;#####################################################
;#####################################################
bdb_oem:        DB      'MSWIN4.1'
bdb_bytes_per_sector:       DW      512
bdb_sectors_per_cluster:    DB      1
bdb_reserved_sectors:       DW      1
bdb_fat_counts:             DB      2
bdb_root_dir_entries:       DW      224
bdb_total_sectors:          DW      2880
bdb_media_descriptor:       DB      0xF0
bdb_sectors_per_fat:        DW      9
bdb_sectors_per_track:      DW      18
bdb_heads:                  DW      2
bdb_hidden_sectors:         DD      0
bdb_large_sector_count:     DD      0

ebr_drive_number:          DB      0
ebr_reserved:              DB      0
ebr_signature:            DB      0x29
ebr_volume_id:             DD      0x12345678
ebr_volume_label:          DB      'BUZZ_OS    '
ebr_file_system_type:      DB      'FAT12   '
;#####################################################
;#####################################################
;#####################################################

; Bootloader code starts here
main:
    MOV ax, 0
    MOV ds, ax
    MOV es, ax
    MOV ss, ax

    MOV sp, 0x7C00

    MOV [ebr_drive_number], dl
    MOV ax, 1
    MOV cl, 1
    MOV bx, 0x7E00
    CALL disk_read

    MOV si, os_boot_msg
    CALL print
    HLT

halt:
    JMP halt


lba_to_chs:
    PUSH ax
    PUSH dx

   ; input : LBA index in ax
   ; cx [bits 0-5] : sector number
   ; cx [bits 6-15] : cylinder number
   ; dh : head number

    XOR dx, dx
    DIV word [bdb_sectors_per_track] ; (LBA % sectors_per_track) + 1 = sector
    INC dx ; sector
    MOV cx, dx

    XOR dx, dx
    DIV word [bdb_heads] ; (LBA / sectors_per_track) % heads = head

    MOV dh, dl ; head
    MOV ch, al
    SHL ah, 6 ; higher 2 bits of cylinder number
    ; |F|E|D|C|B|A|9|8|7|6|5-0|  CX
	;  | | | | | | | | | |	`-----	sector number
	;  | | | | | | | |  `---------  high order 2 bits of track/cylinder
	;   `------------------------  low order 8 bits of track/cyl number
    OR cl, ah ; cylinder 
    ; cyclinder = (LBA / sectors_per_track) / heads 


    POP ax
    MOV dl, al
    POP ax

    RET


disk_read:
    PUSH ax
    PUSH bx
    PUSH cx
    PUSH dx
    PUSH di

    CALL lba_to_chs

    MOV ah, 0x02
    MOV di, 3   ;counter

retry:
    STC
    INT 13h
    jnc doneRead

    call diskReset
    DEC di
    JNZ retry 

failDiskRead:
    MOV si, read_failure
    CALL print
    HLT
    JMP halt

diskReset:
    PUSHA
    MOV ah, 0
    INT 13h
    JC failDiskRead
    POPA
    RET

doneRead:
    POP di
    POP dx
    POP cx
    POP bx
    POP ax
    RET

print: 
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

os_boot_msg: DB 'OS Bootloader Loaded Successfully!', 0x0D, 0x0A, 0
read_failure: DB 'Disk Read Failure!', 0x0D, 0x0A, 0

TIMES 510 - ($ - $$) DB 0
DW 0AA55h
