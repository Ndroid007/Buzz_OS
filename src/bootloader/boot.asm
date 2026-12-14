ORG 0x7C00
BITS 16

JMP SHORT main
NOP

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

TIMES 510 - ($ - $$) DB 0
DW 0AA55h
