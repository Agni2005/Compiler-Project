#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "optimizer.h"

#define MAX_BINDINGS 256
#define MAX_EXPRS 256

typedef struct Binding {
    char name[MAX_NAME_LEN];
    char value[MAX_NAME_LEN];
} Binding;

typedef struct ExprEntry {
    TacOp op;
    char arg1[MAX_NAME_LEN];
    char arg2[MAX_NAME_LEN];
    char result[MAX_NAME_LEN];
} ExprEntry;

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

static int is_temp_name(const char *text)
{
    return text && text[0] == 't';
}

static void copy_instr(TacInstr *dst, const TacInstr *src)
{
    memcpy(dst, src, sizeof(TacInstr));
}

static int find_binding(Binding *bindings, int binding_count, const char *name)
{
    int i;

    for (i = 0; i < binding_count; i++) {
        if (strcmp(bindings[i].name, name) == 0) {
            return i;
        }
    }
    return -1;
}

static void clear_binding(Binding *bindings, int *binding_count, const char *name)
{
    int idx = find_binding(bindings, *binding_count, name);

    if (idx < 0) {
        return;
    }

    bindings[idx] = bindings[*binding_count - 1];
    (*binding_count)--;
}

static void set_binding(Binding *bindings, int *binding_count, const char *name, const char *value)
{
    int idx = find_binding(bindings, *binding_count, name);

    if (idx < 0) {
        idx = (*binding_count)++;
    }

    snprintf(bindings[idx].name, MAX_NAME_LEN, "%s", name);
    snprintf(bindings[idx].value, MAX_NAME_LEN, "%s", value);
}

static void propagate_operand(char *operand, Binding *bindings, int binding_count)
{
    int idx;

    if (!operand[0] || is_number(operand)) {
        return;
    }

    idx = find_binding(bindings, binding_count, operand);
    if (idx >= 0) {
        snprintf(operand, MAX_NAME_LEN, "%s", bindings[idx].value);
    }
}

static void invalidate_exprs(ExprEntry *exprs, int *expr_count, const char *name)
{
    int i = 0;

    while (i < *expr_count) {
        if (strcmp(exprs[i].arg1, name) == 0 || strcmp(exprs[i].arg2, name) == 0 || strcmp(exprs[i].result, name) == 0) {
            exprs[i] = exprs[*expr_count - 1];
            (*expr_count)--;
        } else {
            i++;
        }
    }
}

static int find_expr(ExprEntry *exprs, int expr_count, TacOp op, const char *arg1, const char *arg2)
{
    int i;

    for (i = 0; i < expr_count; i++) {
        if (exprs[i].op == op &&
            strcmp(exprs[i].arg1, arg1) == 0 &&
            strcmp(exprs[i].arg2, arg2) == 0) {
            return i;
        }
    }
    return -1;
}

static void add_expr(ExprEntry *exprs, int *expr_count, const TacInstr *instr)
{
    if (*expr_count >= MAX_EXPRS) {
        return;
    }

    exprs[*expr_count].op = instr->op;
    snprintf(exprs[*expr_count].arg1, MAX_NAME_LEN, "%s", instr->arg1);
    snprintf(exprs[*expr_count].arg2, MAX_NAME_LEN, "%s", instr->arg2);
    snprintf(exprs[*expr_count].result, MAX_NAME_LEN, "%s", instr->result);
    (*expr_count)++;
}

static int fold_constants(TacInstr *instr)
{
    long left;
    long right;
    long value;

    if (!is_number(instr->arg1) || !is_number(instr->arg2)) {
        return 0;
    }

    left = strtol(instr->arg1, NULL, 10);
    right = strtol(instr->arg2, NULL, 10);
    value = 0;

    switch (instr->op) {
    case TAC_ADD:
        value = left + right;
        break;
    case TAC_SUB:
        value = left - right;
        break;
    case TAC_MUL:
        value = left * right;
        break;
    case TAC_DIV:
        if (right == 0) {
            return 0;
        }
        value = left / right;
        break;
    case TAC_LT:
        value = left < right;
        break;
    case TAC_GT:
        value = left > right;
        break;
    case TAC_EQ:
        value = left == right;
        break;
    case TAC_NE:
        value = left != right;
        break;
    default:
        return 0;
    }

    instr->op = TAC_ASSIGN;
    snprintf(instr->arg1, MAX_NAME_LEN, "%ld", value);
    instr->arg2[0] = '\0';
    return 1;
}

static void simplify_algebra(TacInstr *instr)
{
    if (instr->op == TAC_ADD) {
        if (strcmp(instr->arg1, "0") == 0) {
            instr->op = TAC_ASSIGN;
            snprintf(instr->arg1, MAX_NAME_LEN, "%s", instr->arg2);
            instr->arg2[0] = '\0';
        } else if (strcmp(instr->arg2, "0") == 0) {
            instr->op = TAC_ASSIGN;
            instr->arg2[0] = '\0';
        }
    } else if (instr->op == TAC_SUB) {
        if (strcmp(instr->arg2, "0") == 0) {
            instr->op = TAC_ASSIGN;
            instr->arg2[0] = '\0';
        }
    } else if (instr->op == TAC_MUL) {
        if (strcmp(instr->arg1, "0") == 0 || strcmp(instr->arg2, "0") == 0) {
            instr->op = TAC_ASSIGN;
            snprintf(instr->arg1, MAX_NAME_LEN, "0");
            instr->arg2[0] = '\0';
        } else if (strcmp(instr->arg1, "1") == 0) {
            instr->op = TAC_ASSIGN;
            snprintf(instr->arg1, MAX_NAME_LEN, "%s", instr->arg2);
            instr->arg2[0] = '\0';
        } else if (strcmp(instr->arg2, "1") == 0) {
            instr->op = TAC_ASSIGN;
            instr->arg2[0] = '\0';
        }
    } else if (instr->op == TAC_DIV) {
        if (strcmp(instr->arg2, "1") == 0) {
            instr->op = TAC_ASSIGN;
            instr->arg2[0] = '\0';
        }
    }
}

int optimize_tac(const TacInstr *input, int count, TacInstr *output)
{
    Binding bindings[MAX_BINDINGS];
    ExprEntry exprs[MAX_EXPRS];
    int binding_count = 0;
    int expr_count = 0;
    int out_count = 0;
    int i;

    memset(bindings, 0, sizeof(bindings));
    memset(exprs, 0, sizeof(exprs));

    for (i = 0; i < count; i++) {
        TacInstr current;
        int existing_expr;

        copy_instr(&current, &input[i]);

        if (current.op == TAC_LABEL || current.op == TAC_GOTO || current.op == TAC_IF_FALSE_GOTO) {
            binding_count = 0;
            expr_count = 0;
        }

        propagate_operand(current.arg1, bindings, binding_count);
        propagate_operand(current.arg2, bindings, binding_count);

        fold_constants(&current);
        simplify_algebra(&current);

        if (current.op == TAC_ADD || current.op == TAC_SUB || current.op == TAC_MUL || current.op == TAC_DIV ||
            current.op == TAC_LT || current.op == TAC_GT || current.op == TAC_EQ || current.op == TAC_NE) {
            existing_expr = find_expr(exprs, expr_count, current.op, current.arg1, current.arg2);
            if (existing_expr >= 0) {
                current.op = TAC_ASSIGN;
                snprintf(current.arg1, MAX_NAME_LEN, "%s", exprs[existing_expr].result);
                current.arg2[0] = '\0';
            }
        }

        output[out_count++] = current;

        if (current.op == TAC_ASSIGN && is_number(current.arg1)) {
            set_binding(bindings, &binding_count, current.result, current.arg1);
        } else if (current.op == TAC_ASSIGN && is_temp_name(current.arg1)) {
            clear_binding(bindings, &binding_count, current.result);
        } else if (current.op == TAC_ADD || current.op == TAC_SUB || current.op == TAC_MUL || current.op == TAC_DIV ||
                   current.op == TAC_LT || current.op == TAC_GT || current.op == TAC_EQ || current.op == TAC_NE) {
            clear_binding(bindings, &binding_count, current.result);
            invalidate_exprs(exprs, &expr_count, current.result);
            add_expr(exprs, &expr_count, &current);
        } else if (current.op == TAC_ASSIGN) {
            clear_binding(bindings, &binding_count, current.result);
            invalidate_exprs(exprs, &expr_count, current.result);
        }

        if (current.op == TAC_GOTO || current.op == TAC_IF_FALSE_GOTO || current.op == TAC_LABEL) {
            binding_count = 0;
            expr_count = 0;
        }
    }

    return out_count;
}
