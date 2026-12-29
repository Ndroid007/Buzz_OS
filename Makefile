ASM=nasm
CC16=/opt/watcom/binl/wcc
CFLAGS16=-s -wx -ms -zl -zq			# -s   = removing stackoverflow check
									# -wx  = warning level max
									# -ms  = mem model for compiler (ms -> small model [16 and 32 bits])
									# -zl  = don't link libraries and references from C
									# -zq  = switch to set compiler run quietly
LD16=/opt/watcom/binl/wlink			# Linker
ASM_FLAGS=-f obj
SRC_DIR=src
BUILD_DIR=build

all: floppy_image
# 
# Floppy image
# 
floppy_image: $(BUILD_DIR)/main.img
$(BUILD_DIR)/main.img: kernel bootloader
	dd if=/dev/zero of=$(BUILD_DIR)/main.img bs=512 count=2880
	mkfs.fat -F 12 -n "buzz_OS" $(BUILD_DIR)/main.img
	dd if=$(BUILD_DIR)/bootloader.bin of=$(BUILD_DIR)/main.img conv=notrunc
	mcopy -i $(BUILD_DIR)/main.img $(BUILD_DIR)/kernel.bin "::kernel.bin"

# 
# Bootloader
# 
bootloader: $(BUILD_DIR)/bootloader.bin
$(BUILD_DIR)/bootloader.bin: $(SRC_DIR)/bootloader/boot.asm
	$(ASM) -f bin -o $(BUILD_DIR)/bootloader.bin $(SRC_DIR)/bootloader/boot.asm

# 
# Kernel
#
# 		FOLLOWING '{}' WILL SET THE ORDER OF CODE BLOCKS IN MEM
# 		BUT CLASS ORDER DOMINATES DESCRIBED IN `linker.lnk` 
kernel: $(BUILD_DIR)/kernel.bin
$(BUILD_DIR)/kernel.bin: clean always
	$(ASM) $(ASM_FLAGS) -o $(BUILD_DIR)/kernel/asm/main.obj $(SRC_DIR)/kernel/main.asm
	$(ASM) $(ASM_FLAGS) -o $(BUILD_DIR)/kernel/asm/print.obj $(SRC_DIR)/kernel/print.asm
	$(CC16) $(CFLAGS16) -fo=$(BUILD_DIR)/kernel/c/main.obj $(SRC_DIR)/kernel/main.c
	$(CC16) $(CFLAGS16) -fo=$(BUILD_DIR)/kernel/c/stdio.obj $(SRC_DIR)/kernel/stdio.c
	$(LD16) NAME $(BUILD_DIR)/kernel.bin FILE \
		\{\
			$(BUILD_DIR)/kernel/asm/main.obj \
			$(BUILD_DIR)/kernel/c/main.obj \
			$(BUILD_DIR)/kernel/asm/print.obj \
			$(BUILD_DIR)/kernel/c/stdio.obj \
		\} \
		OPTION MAP=${BUILD_DIR}/kernel.map @${SRC_DIR}/kernel/linker.lnk

always:
	mkdir -p $(BUILD_DIR)
	mkdir -p $(BUILD_DIR)/kernel
	mkdir -p $(BUILD_DIR)/kernel/asm
	mkdir -p $(BUILD_DIR)/kernel/c
 
clean:
	rm -rf $(BUILD_DIR)/*