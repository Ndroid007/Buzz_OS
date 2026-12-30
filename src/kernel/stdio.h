#pragma once
#include "stdint.h"

void putc(char c);
void puts(const char* str);
void _cdecl printf(const char* fmt, ...);
void puts_f(const char far* s);
int * printf_number( int* , int , bool , int );


/*-------------------------------------------------------*/
// For `PRINTF`:-  
//          - output string is describe in different states
//          - and string format with diff sizes
#define PRINTF_STATE_START 0        // normal char
#define PRINTF_STATE_LENGTH 1       // found % and checking length (l,h)
// finding size for format(state1)
#define PRINTF_STATE_SHORT 2        // found short size()
#define PRINTF_STATE_LONG 3         // found long size()
#define PRINTF_STATE_SPEC 4          // Print by substitution of specifier with arg

//  different lengths
#define PRINTF_LENGTH_START 0
#define PRINTF_LENGTH_SHORT_SHORT 1
#define PRINTF_LENGTH_SHORT 2
#define PRINTF_LENGTH_LONG 3
#define PRINTF_LENGTH_LONG_LONG 4

/*-------------------------------------------------------*/
