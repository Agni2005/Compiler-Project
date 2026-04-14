#ifndef SYMBOL_TABLE_H
#define SYMBOL_TABLE_H

void init_table(void);
int add_var(const char *name);
int find_var(const char *name);
void show_table(void);

#endif
