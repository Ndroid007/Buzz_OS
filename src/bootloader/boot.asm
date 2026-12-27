ORG 0x7c00

BITS 16

codeSection:
    JMP SHORT main         ; Offset 0x0000
    NOP                     ; Offset 0x0002


; #########################################
; # BIOS parameter Block (BPB) structure ##
; #########################################
_BIOS_Parameter_Block:
    bpb_oem_name:       ; Offset 0x0003       #
        db 'MKDOSFS '
    bpb_bytes_per_sector:   ; Offset 0x000B   #
        dw 512

    bpb_sectors_per_cluster: ; Offset 0x000D  #
        db 1

    bpb_reserved_sectors: ; Offset 0x000E     #
        dw 1

    bpb_number_of_fats: ; Offset 0x0010       #
        db 2

    bpb_root_entries: ; Offset 0x0011         #
        dw 224

    bpb_total_sectors: ; Offset 0x0013        #
        dw 2880

    bpb_media: ; Offset 0x0015                #
        db 0xF0

    bpb_sectors_per_fat: ; Offset 0x0016      #
        dw 9

    bpb_sectors_per_track: ; Offset 0x0018    #
        dw 18

    bpb_heads: ; Offset 0x001A                #
        dw 2

    bpb_hidden_sectors: ; Offset 0x001C       #
        dd 0

    bpb_total_sectors_large: ; Offset 0x0020  #
        dd 0

    ; # Extended Boot record (EBR) structure ##

    _extended_boot_record_section:
        ebr_drive_number: ; Offset 0x0024         #
            db 0

        ebr_reserved1: ; Offset 0x0025            #
            db 0

        ebr_boot_signature: ; Offset 0x0026       #
            db 0x29

        ebr_volume_id: ; Offset 0x0027            #
            dd 0x12345678

        ebr_volume_label: ; Offset 0x002B         #
            db 'FUDU FAT12 '

        ebr_file_system_type: ; Offset 0x0036     #
            db 'FAT12   '
; #########################################

; ***********************************
; * MAIN ****************************
; ***********************************
main:
    MOV ax, 0
    MOV ds, ax
    MOV es, ax
    MOV ss, ax

    MOV sp, 0x7c00

    MOV [ebr_drive_number], dl
    MOV ax, 1
    MOV cl, 1
    MOV bx, 0x7e00
    CALL diskRead

    MOV si, os_boot_msg
    CALL print

    MOV bx, buffer
    CALL load_root_dir

    XOR bx, bx
    MOV di, buffer
    CALL searchKernelFile


    JMP halt
; ***********************************

;************************************
    ; A disk in FAT12 comprised of 4 parts/segments:
    ; SEG 1. reserved segment   [size & desc.]= consists of 1 sector(512 bytes), have BIOS Param Block and Boot-loader 
    ; SEG 2. FAT segment        [size & desc.]= sectors per FAT * number of FAT (9*2=18 sectors)
    ; SEG 3. Root Dir                      ...= root dir entries * size of each entry (224 * 32 = 7168 bytes), located at 19th sector
    ; SEG 4. DATA segment       ...        ...= (remaining space) 
;************************************

load_root_dir:
; ###################################
; # load root dir subrout/func ######
; 
; INPUT :-
;   bx = buffer address
;
; OUTPUT:-
;   - loads directory entries at address pointed by `[bx]`
; ###################################
    PUSH bx
    MOV ax, [bpb_sectors_per_fat]
    MOV bl, [bpb_number_of_fats]
    XOR bh, bh
    MUL bx
    ADD ax, [bpb_reserved_sectors]  ;|-->LBA of the root dir
    PUSH ax                         ;|-^ 

    MOV ax, [bpb_root_entries]
    SHL ax, 5       ; ax *= 32 (each root entry has 32 bytes size)
    XOR dx, dx
    DIV word [bpb_bytes_per_sector] ; total sectors for root dir = (num of dir entry * 32) / bytes per sector

    TEST dx, dx                 ; checking remainder
    JZ _rootDirAfter
    INC ax                      ; Rounding OFF

    _rootDirAfter:
        MOV cl, al              ; number of sector to read for the root dir entries
        POP ax                  ; LBA of Root dir, getting back from stack
        MOV dl, [ebr_drive_number]
        POP bx                  ; POPing buffer address
        CALL diskRead
        
    RET 
; ###################################

; ###################################
searchKernelFile:
; # seacrh kernel subrout/func ######
; INPUT :-
;   bx = 0 (will keep the file count)
;   di = root dir entries address [buffer]
;
; OUTPUT:-
;   
; ###################################
    MOV si, file_kernel_bin
    MOV cx, 11
    PUSH di
    REPE CMPSB              ; * REPE(repeat times `cx` if cmp equal ZF=1 and ), CMPSB(cmp ds:si and es:di and sets flags) 
    POP di          ; getting back the current file address in root entries
    JE _foundKernel

    ADD di, 32      ; address of next file entry
    INC bx
    CMP bx, [bpb_root_entries]  ; Compare to check if not all files are read
    JL searchKernelFile     ; * will Jump if comparision is less 

    JMP _kernelNotFound

    _foundKernel:   ; Finding associated cluster with that Kernel
        MOV ax, [di+26]         ; Offset to first logical cluster field/entry value
        MOV [kernel_cluster], ax

        MOV ax, [bpb_reserved_sectors]  ;--------> Loading File Allocation Table
        MOV bx, buffer                  ;-----^    to locate data for the entry
        MOV cl, [bpb_sectors_per_fat]   ;----^
        MOV dl, [ebr_drive_number]      ;---^
        CALL diskRead                   ;--^

        MOV bx, kernel_load_segment  ; will load Kernel at this location segment
        MOV es, bx                   ; setting the segment
        MOV bx, kernel_load_offset   ; setting OFFSET

    _loadKernelLoop:
        ; LBA_data_cluster = (reserved_seg + FAT_seg + root_dir)[33] + (cluster - 2) x (sector_per_cluster[1])
        ; LBA_data_cluster = 33 + (cluster -2)X1 = 33 - 2 + cluster = [31 +cluster]
        MOV ax, [kernel_cluster]    ; Current cluster that we read
        ADD ax, 31              ; LBA_data_cluster = 31 + cluster
        MOV cl, 1
        MOV dl, [ebr_drive_number]
        CALL diskRead

        ADD bx, [bpb_bytes_per_sector]

        ; FAT12 -> FAT entry has 12 bits -> 1.5 bytes
        ; byte address: addr = cluster * 1.5 = ((cluster * 3)/2)
        ;       even (no remainder) -> entry read -> [high= Lower 4 bits (addr + 1) , low= full bytes (addr)] = WORD read at {addr} OR 0x0FFFh
        ;       odd  (remainder)    -> entry read -> Read WORD at {addr} then remove Lower nibble = WORD read at {addr} OR 0xFFF0h then SHR by 4
        MOV ax, [kernel_cluster]
        MOV cx, 3
        MUL cx
        MOV cx, 2
        DIV cx      ; (cluster * 3)/2 = cluster * 1.5

        MOV si, buffer
        ADD si, ax
        MOV ax, [ds:si]

        OR  dx, dx      ; checking remainder
        JZ _even

    _odd:
        SHR ax, 4
        JMP _nextClusterAfter

    _even:
        AND ax, 0x0FFF

    _nextClusterAfter:
        CMP ax, 0x0FF8
        JAE _readFinish
    
        MOV [kernel_cluster], ax
        JMP _loadKernelLoop

    _readFinish:
        MOV dl, [ebr_drive_number]
        MOV ax, kernel_load_segment
        MOV ds, ax
        MOV es, ax

    JMP kernel_load_segment:kernel_load_offset
    
    JMP halt

    _kernelNotFound:
        MOV si, msg_kernel_not_found
        CALL print
        ; Not Found Thing
        RET
; ###################################

; ###################################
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


LbaToChs:
; ##########################################
; # LBA to CHS conversion subrout/Func ##### 
;
; 	 |F|E|D|C|B|A|9|8|7|6|5-0|  CX
;    | | | | | | | | | |	`-----	sector number
;    `------------------------  low order 8 bits of track/cyl number
;    | | | | | | | |  `---------  high order 2 bits of track/cylinder
;
; INPUT :- LBA index in ax
;
; OUTPUT:- 
;   cx [bits 0-5 ]= sector number
;   cx [bits 6-15]= cylinder
;   dh            = head
; ##########################################
    PUSH ax
    PUSH dx

    ; Setting sector
    XOR dx, dx
        ; sector = (LBA % sectors per track) + 1
    DIV word [bpb_sectors_per_track]       ; ax = quotient (LBA / sector per track), dx = remainder (sector - 1)
    INC dx                  ; Sector number starts from 1
    MOV cx, dx


    ;setting cylinder 
    XOR dx, dx
    DIV word [bpb_heads]    ; ax = cylinder[LBA /(sectors per track * heads)], dx = remainder(head)
    
    MOV ch, al
    SHL ah, 6   ; -| _> Refer top of LbaToChs
    OR cl, ah   ; -|

    ; setting head
    MOV dh, dl

    POP ax      ; POPing value of dx
    MOV dl, al  ; preserving dl
    POP ax      ; Getting ax back

    RET
; ##########################################


diskReset:
; ##########################################
; # Disk Reset Subroutine ####################
; INPUT :-
;   AH = 00
;   DL = drive number (0=A:, 1=2nd floppy, 80h=drive 0, 81h=drive 1)
;
; OUTPUT:-
;   AH = status (see INT 13,STATUS)
;   CF = 0 if successful
;      = 1 if error
;
; NOTE  :- BIOS disk resets should be retried at least three times
;
; ##########################################
    PUSHA
    MOV ah, 0
    STC         ; Setting Carry to later verify
    INT 0x13
    JC failDiskRead
    POPA
    RET
; ##########################################


diskRead:
; ##########################################
; # Disk Read Subroutine ###################
;
; INPUT :-
;   
;   dl          = drive number
;   ax          = sector number
;   cx          = number of sectors to read
;   bx | es:bx  = pointer to buffer
;   
; OUTPUT:-
;   - Will Put disk read data into memory at address pointed by `[bx]`
;
; ##########################################
    PUSH ax
    PUSH bx
    PUSH cx
    PUSH dx
    PUSH di

    CALL LbaToChs
    
    MOV ah, 0x02
    MOV di, 3           ; counter, 3 times needed for disk retry

    ; NOTE:- 
    ;   - BIOS disk reads should be retried at least three times and the controller should be reset upon error detection
    retry:
        STC
        INT 0x13
        JNC _doneRead

        CALL diskReset
        DEC di
        TEST di, di
        JNZ retry
        ; if Not read in 3 times then it should jump to failure
        JMP failDiskRead

    _doneRead:
    POP di
    POP dx
    POP cx
    POP bx
    POP ax
    RET
; ###################################

failDiskRead:
; ###################################
; # Disk failure subrout/func
; ###################################
    MOV si, read_failure
    CALL print
    JMP halt
; ###################################



halt:
; # Halt/ END #########################
    HLT
    JMP halt
;######################################

msg_os_boot: DB 'OS Successfully Loaded', 0x0D, 0x0A, 0
msg_read_failure: DB 'Disk Read Failed', 0x0D, 0x0A, 0
msg_kernel_not_found: DB 'KERNEL.BIN not found!', 0x0D, 0x0A, 0
file_kernel_bin: DB 'KERNEL  BIN'   ; padded acc to FAT12 convention (11 BITS)
kernel_cluster: DW 0


kernel_load_segment EQU 0x2000
kernel_load_offset EQU 0

sectorEnd:
    ; Fill the rest of the sector with zeros
    TIMES 510 - ($ - $$) db 0

; Boot sector signature
signature: 
    dw 0xAA55

buffer:
