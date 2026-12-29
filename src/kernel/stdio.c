#include "stdio.h"
#include "print.h"

void putc(char c){
    x86_Video_WriterCharTeletype(c,0);
}

void puts(const char* s){
    while(*s){
        putc(*s);
        s++;
    }
}

void _cdecl printf(const char* fmt, ...){
    
}