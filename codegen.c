#include <stdio.h>
#include <string.h>

#include "codegen.h"

static TacInstr tac_buffer[MAX_TAC];
static int tac_count = 0;

static int is_number(const char *text)
{
    int i = 0;

    if (!text || !text[0]) {
        return 0;
    }

    if (text[0] == '-') {
        i = 1;
    }

    for (; text[i]; i++) {
        if (text[i] < '0' || text[i] > '9') {
            return 0;
        }
    }

    return 1;
}

static void load_operand(const char *reg, const char *operand)
{
    if (is_number(operand)) {
        printf("LOADI %s, %s\n", reg, operand);
    } else {
        printf("LOAD %s, %s\n", reg, operand);
    }
}

void reset_codegen(void)
{
    tac_count = 0;
    memset(tac_buffer, 0, sizeof(tac_buffer));
}

void emit_tac(TacOp op, const char *result, const char *arg1, const char *arg2)
{
    if (tac_count >= MAX_TAC) {
        return;
    }

    tac_buffer[tac_count].op = op;
    snprintf(tac_buffer[tac_count].result, MAX_NAME_LEN, "%s", result ? result : "");
    snprintf(tac_buffer[tac_count].arg1, MAX_NAME_LEN, "%s", arg1 ? arg1 : "");
    snprintf(tac_buffer[tac_count].arg2, MAX_NAME_LEN, "%s", arg2 ? arg2 : "");
    tac_count++;
}

const TacInstr *get_tac_buffer(void)
{
    return tac_buffer;
}

int get_tac_count(void)
{
    return tac_count;
}

void print_tac(const TacInstr *code, int count, const char *title)
{
    int i;

    printf("========== %s ==========\n", title);
    for (i = 0; i < count; i++) {
        switch (code[i].op) {
        case TAC_ASSIGN:
            printf("%s = %s\n", code[i].result, code[i].arg1);
            break;
        case TAC_ADD:
            printf("%s = %s + %s\n", code[i].result, code[i].arg1, code[i].arg2);
            break;
        case TAC_SUB:
            printf("%s = %s - %s\n", code[i].result, code[i].arg1, code[i].arg2);
            break;
        case TAC_MUL:
            printf("%s = %s * %s\n", code[i].result, code[i].arg1, code[i].arg2);
            break;
        case TAC_DIV:
            printf("%s = %s / %s\n", code[i].result, code[i].arg1, code[i].arg2);
            break;
        case TAC_LT:
            printf("%s = %s < %s\n", code[i].result, code[i].arg1, code[i].arg2);
            break;
        case TAC_GT:
            printf("%s = %s > %s\n", code[i].result, code[i].arg1, code[i].arg2);
            break;
        case TAC_EQ:
            printf("%s = %s == %s\n", code[i].result, code[i].arg1, code[i].arg2);
            break;
        case TAC_NE:
            printf("%s = %s != %s\n", code[i].result, code[i].arg1, code[i].arg2);
            break;
        case TAC_LABEL:
            printf("%s:\n", code[i].result);
            break;
        case TAC_GOTO:
            printf("goto %s\n", code[i].result);
            break;
        case TAC_IF_FALSE_GOTO:
            printf("ifFalse %s goto %s\n", code[i].arg1, code[i].result);
            break;
        }
    }
    printf("\n");
}

void generate_target_code(const TacInstr *code, int count)
{
    int i;

    printf("========== TARGET CODE GENERATION ==========\n");
    printf("Target ISA: ToyRISC with registers R1-R4 and instructions LOAD, LOADI, STORE, ADD, SUB, MUL, DIV, CMP_LT, CMP_GT, CMP_EQ, CMP_NE, JZ, JMP.\n\n");

    for (i = 0; i < count; i++) {
        switch (code[i].op) {
        case TAC_ASSIGN:
            load_operand("R1", code[i].arg1);
            printf("STORE R1, %s\n", code[i].result);
            break;
        case TAC_ADD:
            load_operand("R1", code[i].arg1);
            load_operand("R2", code[i].arg2);
            printf("ADD R1, R2\n");
            printf("STORE R1, %s\n", code[i].result);
            break;
        case TAC_SUB:
            load_operand("R1", code[i].arg1);
            load_operand("R2", code[i].arg2);
            printf("SUB R1, R2\n");
            printf("STORE R1, %s\n", code[i].result);
            break;
        case TAC_MUL:
            load_operand("R1", code[i].arg1);
            load_operand("R2", code[i].arg2);
            printf("MUL R1, R2\n");
            printf("STORE R1, %s\n", code[i].result);
            break;
        case TAC_DIV:
            load_operand("R1", code[i].arg1);
            load_operand("R2", code[i].arg2);
            printf("DIV R1, R2\n");
            printf("STORE R1, %s\n", code[i].result);
            break;
        case TAC_LT:
            load_operand("R1", code[i].arg1);
            load_operand("R2", code[i].arg2);
            printf("CMP_LT R1, R2\n");
            printf("STORE R1, %s\n", code[i].result);
            break;
        case TAC_GT:
            load_operand("R1", code[i].arg1);
            load_operand("R2", code[i].arg2);
            printf("CMP_GT R1, R2\n");
            printf("STORE R1, %s\n", code[i].result);
            break;
        case TAC_EQ:
            load_operand("R1", code[i].arg1);
            load_operand("R2", code[i].arg2);
            printf("CMP_EQ R1, R2\n");
            printf("STORE R1, %s\n", code[i].result);
            break;
        case TAC_NE:
            load_operand("R1", code[i].arg1);
            load_operand("R2", code[i].arg2);
            printf("CMP_NE R1, R2\n");
            printf("STORE R1, %s\n", code[i].result);
            break;
        case TAC_LABEL:
            printf("%s:\n", code[i].result);
            break;
        case TAC_GOTO:
            printf("JMP %s\n", code[i].result);
            break;
        case TAC_IF_FALSE_GOTO:
            load_operand("R1", code[i].arg1);
            printf("JZ R1, %s\n", code[i].result);
            break;
        }
    }
    printf("\n");
}
