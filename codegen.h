#ifndef CODEGEN_H
#define CODEGEN_H

#define MAX_TAC 1024
#define MAX_NAME_LEN 32

typedef enum TacOp {
    TAC_ASSIGN,
    TAC_ADD,
    TAC_SUB,
    TAC_MUL,
    TAC_DIV,
    TAC_LT,
    TAC_GT,
    TAC_EQ,
    TAC_NE,
    TAC_LABEL,
    TAC_GOTO,
    TAC_IF_FALSE_GOTO
} TacOp;

typedef struct TacInstr {
    TacOp op;
    char result[MAX_NAME_LEN];
    char arg1[MAX_NAME_LEN];
    char arg2[MAX_NAME_LEN];
} TacInstr;

void reset_codegen(void);
void emit_tac(TacOp op, const char *result, const char *arg1, const char *arg2);
const TacInstr *get_tac_buffer(void);
int get_tac_count(void);
void print_tac(const TacInstr *code, int count, const char *title);
void generate_target_code(const TacInstr *code, int count);

#endif
