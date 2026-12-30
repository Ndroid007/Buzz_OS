#include "stdint.h"
#include "stdio.h"

void _cdecl cstart_(){
    puts("Hello World from C!");
    printf("Formated: %% %c %s\r\n", 'F', "Hello");
}