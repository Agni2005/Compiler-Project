#include <stdio.h>
#include <string.h>

#include "symbol_table.h"

#define MAX_SYMBOLS 256
#define MAX_SYMBOL_LEN 32

static char symbols[MAX_SYMBOLS][MAX_SYMBOL_LEN];
static int symbol_count = 0;

void init_table(void)
{
    symbol_count = 0;
    memset(symbols, 0, sizeof(symbols));
}

int find_var(const char *name)
{
    int i;

    for (i = 0; i < symbol_count; i++) {
        if (strcmp(symbols[i], name) == 0) {
            return 1;
        }
    }
    return 0;
}

int add_var(const char *name)
{
    if (find_var(name) || symbol_count >= MAX_SYMBOLS) {
        return 0;
    }

    snprintf(symbols[symbol_count], MAX_SYMBOL_LEN, "%s", name);
    symbol_count++;
    return 1;
}

void show_table(void)
{
    int i;

    for (i = 0; i < symbol_count; i++) {
        printf("%d. %s : int\n", i + 1, symbols[i]);
    }
}
