%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "codegen.h"
#include "optimizer.h"
#include "symbol_table.h"

int yylex(void);
void yyerror(const char *s);

typedef enum NodeKind {
    NODE_PROGRAM,
    NODE_DECL,
    NODE_BLOCK,
    NODE_ASSIGN,
    NODE_IF,
    NODE_WHILE,
    NODE_NUM,
    NODE_ID,
    NODE_BINOP
} NodeKind;

typedef enum BinOp {
    OP_ADD,
    OP_SUB,
    OP_MUL,
    OP_DIV,
    OP_LT,
    OP_GT,
    OP_EQ,
    OP_NE
} BinOp;

typedef struct ASTNode {
    NodeKind kind;
    BinOp op;
    char *name;
    int value;
    struct ASTNode *left;
    struct ASTNode *right;
    struct ASTNode *third;
    struct ASTNode *next;
} ASTNode;

typedef struct TokenLog {
    char token[32];
    char lexeme[64];
} TokenLog;

static ASTNode *root = NULL;
static TokenLog lexical_tokens[1024];
static int lexical_token_count = 0;
static int syntax_ok = 1;
static int semantic_ok = 1;

static ASTNode *append_node(ASTNode *list, ASTNode *node);
static char *clone_text(const char *text);
static ASTNode *make_program(ASTNode *decls, ASTNode *stmts);
static ASTNode *make_decl(char *name);
static ASTNode *make_block(ASTNode *stmts);
static ASTNode *make_assign(char *name, ASTNode *expr);
static ASTNode *make_if(ASTNode *cond, ASTNode *then_branch, ASTNode *else_branch);
static ASTNode *make_while(ASTNode *cond, ASTNode *body);
static ASTNode *make_num(int value);
static ASTNode *make_id(char *name);
static ASTNode *make_binop(BinOp op, ASTNode *left, ASTNode *right);
static ASTNode *alloc_node(NodeKind kind);

static void print_lexical_phase(void);
static void print_syntax_phase(void);
static int run_semantic_analysis(ASTNode *program);
static void check_stmt_list(ASTNode *stmt);
static void check_stmt(ASTNode *stmt);
static void check_expr(ASTNode *expr);
static void print_symbol_table_phase(void);

static char *new_temp(void);
static char *new_label(void);
static char *generate_expr_tac(ASTNode *expr);
static void generate_stmt_tac(ASTNode *stmt);
static void generate_stmt_list_tac(ASTNode *stmt);
static void generate_program_tac(ASTNode *program);
static void free_ast(ASTNode *node);

void record_token(const char *token, const char *lexeme);

static int temp_counter = 1;
static int label_counter = 1;
%}

%union {
    int num;
    char *str;
    ASTNode *node;
}

%token INT IF ELSE WHILE
%token ADD SUB MUL DIV
%token LT GT EQ NE
%token ASSIGN
%token SEMI COMMA
%token LP RP LB RB
%token <num> NUM
%token <str> ID

%type <node> prog decls decl ids stmts stmt block expr term factor cond

%left ADD SUB
%left MUL DIV
%nonassoc LOWER_THAN_ELSE
%nonassoc ELSE

%%

prog:
    decls stmts
    {
        root = make_program($1, $2);
        $$ = root;
    }
;

decls:
    decls decl
    {
        $$ = append_node($1, $2);
    }
    |
    {
        $$ = NULL;
    }
;

decl:
    INT ids SEMI
    {
        $$ = $2;
    }
;

ids:
    ids COMMA ID
    {
        $$ = append_node($1, make_decl($3));
    }
    |
    ID
    {
        $$ = make_decl($1);
    }
;

stmts:
    stmts stmt
    {
        $$ = append_node($1, $2);
    }
    |
    {
        $$ = NULL;
    }
;

stmt:
    ID ASSIGN expr SEMI
    {
        $$ = make_assign($1, $3);
    }
    |
    IF LP cond RP block %prec LOWER_THAN_ELSE
    {
        $$ = make_if($3, $5, NULL);
    }
    |
    IF LP cond RP block ELSE block
    {
        $$ = make_if($3, $5, $7);
    }
    |
    WHILE LP cond RP block
    {
        $$ = make_while($3, $5);
    }
    |
    block
    {
        $$ = $1;
    }
;

block:
    LB stmts RB
    {
        $$ = make_block($2);
    }
;

cond:
    expr LT expr
    {
        $$ = make_binop(OP_LT, $1, $3);
    }
    |
    expr GT expr
    {
        $$ = make_binop(OP_GT, $1, $3);
    }
    |
    expr EQ expr
    {
        $$ = make_binop(OP_EQ, $1, $3);
    }
    |
    expr NE expr
    {
        $$ = make_binop(OP_NE, $1, $3);
    }
;

expr:
    expr ADD term
    {
        $$ = make_binop(OP_ADD, $1, $3);
    }
    |
    expr SUB term
    {
        $$ = make_binop(OP_SUB, $1, $3);
    }
    |
    term
    {
        $$ = $1;
    }
;

term:
    term MUL factor
    {
        $$ = make_binop(OP_MUL, $1, $3);
    }
    |
    term DIV factor
    {
        $$ = make_binop(OP_DIV, $1, $3);
    }
    |
    factor
    {
        $$ = $1;
    }
;

factor:
    NUM
    {
        $$ = make_num($1);
    }
    |
    ID
    {
        $$ = make_id($1);
    }
    |
    LP expr RP
    {
        $$ = $2;
    }
;

%%

static ASTNode *alloc_node(NodeKind kind)
{
    ASTNode *node = (ASTNode *)calloc(1, sizeof(ASTNode));
    if (!node) {
        fprintf(stderr, "Memory allocation failed\n");
        exit(EXIT_FAILURE);
    }
    node->kind = kind;
    return node;
}

static char *clone_text(const char *text)
{
    size_t len = strlen(text) + 1;
    char *copy = (char *)malloc(len);

    if (!copy) {
        fprintf(stderr, "Memory allocation failed\n");
        exit(EXIT_FAILURE);
    }

    memcpy(copy, text, len);
    return copy;
}

static ASTNode *append_node(ASTNode *list, ASTNode *node)
{
    ASTNode *cursor;

    if (!list) {
        return node;
    }

    cursor = list;
    while (cursor->next) {
        cursor = cursor->next;
    }
    cursor->next = node;
    return list;
}

static ASTNode *make_program(ASTNode *decls, ASTNode *stmts)
{
    ASTNode *node = alloc_node(NODE_PROGRAM);
    node->left = decls;
    node->right = stmts;
    return node;
}

static ASTNode *make_decl(char *name)
{
    ASTNode *node = alloc_node(NODE_DECL);
    node->name = clone_text(name);
    return node;
}

static ASTNode *make_block(ASTNode *stmts)
{
    ASTNode *node = alloc_node(NODE_BLOCK);
    node->left = stmts;
    return node;
}

static ASTNode *make_assign(char *name, ASTNode *expr)
{
    ASTNode *node = alloc_node(NODE_ASSIGN);
    node->name = clone_text(name);
    node->left = expr;
    return node;
}

static ASTNode *make_if(ASTNode *cond, ASTNode *then_branch, ASTNode *else_branch)
{
    ASTNode *node = alloc_node(NODE_IF);
    node->left = cond;
    node->right = then_branch;
    node->third = else_branch;
    return node;
}

static ASTNode *make_while(ASTNode *cond, ASTNode *body)
{
    ASTNode *node = alloc_node(NODE_WHILE);
    node->left = cond;
    node->right = body;
    return node;
}

static ASTNode *make_num(int value)
{
    ASTNode *node = alloc_node(NODE_NUM);
    node->value = value;
    return node;
}

static ASTNode *make_id(char *name)
{
    ASTNode *node = alloc_node(NODE_ID);
    node->name = clone_text(name);
    return node;
}

static ASTNode *make_binop(BinOp op, ASTNode *left, ASTNode *right)
{
    ASTNode *node = alloc_node(NODE_BINOP);
    node->op = op;
    node->left = left;
    node->right = right;
    return node;
}

void record_token(const char *token, const char *lexeme)
{
    if (lexical_token_count >= (int)(sizeof(lexical_tokens) / sizeof(lexical_tokens[0]))) {
        return;
    }

    snprintf(lexical_tokens[lexical_token_count].token,
             sizeof(lexical_tokens[lexical_token_count].token),
             "%s",
             token);
    snprintf(lexical_tokens[lexical_token_count].lexeme,
             sizeof(lexical_tokens[lexical_token_count].lexeme),
             "%s",
             lexeme);
    lexical_token_count++;
}

static void print_lexical_phase(void)
{
    int i;

    printf("========== LEXICAL ANALYSIS ==========\n");
    for (i = 0; i < lexical_token_count; i++) {
        printf("%-12s : %s\n", lexical_tokens[i].token, lexical_tokens[i].lexeme);
    }
    printf("\n");
}

static void print_syntax_phase(void)
{
    printf("========== SYNTAX ANALYSIS ==========\n");
    if (syntax_ok && root) {
        printf("Parsing successful: input program follows the Toy-C grammar.\n\n");
    } else {
        printf("Parsing failed.\n\n");
    }
}

static void check_expr(ASTNode *expr)
{
    if (!expr) {
        return;
    }

    if (expr->kind == NODE_ID) {
        if (!find_var(expr->name)) {
            semantic_ok = 0;
            printf("Semantic error: variable '%s' used before declaration.\n", expr->name);
        }
        return;
    }

    if (expr->kind == NODE_BINOP) {
        check_expr(expr->left);
        check_expr(expr->right);
    }
}

static void check_stmt(ASTNode *stmt)
{
    if (!stmt) {
        return;
    }

    switch (stmt->kind) {
    case NODE_ASSIGN:
        if (!find_var(stmt->name)) {
            semantic_ok = 0;
            printf("Semantic error: assignment to undeclared variable '%s'.\n", stmt->name);
        }
        check_expr(stmt->left);
        break;
    case NODE_IF:
        check_expr(stmt->left);
        check_stmt(stmt->right);
        check_stmt(stmt->third);
        break;
    case NODE_WHILE:
        check_expr(stmt->left);
        check_stmt(stmt->right);
        break;
    case NODE_BLOCK:
        check_stmt_list(stmt->left);
        break;
    default:
        break;
    }
}

static void check_stmt_list(ASTNode *stmt)
{
    ASTNode *cursor = stmt;

    while (cursor) {
        check_stmt(cursor);
        cursor = cursor->next;
    }
}

static int run_semantic_analysis(ASTNode *program)
{
    ASTNode *cursor;

    init_table();
    semantic_ok = 1;

    printf("========== SEMANTIC ANALYSIS ==========\n");

    cursor = program ? program->left : NULL;
    while (cursor) {
        if (!add_var(cursor->name)) {
            semantic_ok = 0;
            printf("Semantic error: variable '%s' redeclared.\n", cursor->name);
        }
        cursor = cursor->next;
    }

    if (program) {
        check_stmt_list(program->right);
    }

    if (semantic_ok) {
        printf("Semantic analysis successful: declarations and uses are valid.\n\n");
    } else {
        printf("Semantic analysis failed.\n\n");
    }

    return semantic_ok;
}

static void print_symbol_table_phase(void)
{
    printf("========== SYMBOL TABLE ==========\n");
    show_table();
    printf("\n");
}

static char *new_temp(void)
{
    char buffer[32];

    snprintf(buffer, sizeof(buffer), "t%d", temp_counter++);
    return clone_text(buffer);
}

static char *new_label(void)
{
    char buffer[32];

    snprintf(buffer, sizeof(buffer), "L%d", label_counter++);
    return clone_text(buffer);
}

static char *generate_expr_tac(ASTNode *expr)
{
    char buffer[32];
    char *left;
    char *right;
    char *result;
    TacOp op;

    if (expr->kind == NODE_NUM) {
        snprintf(buffer, sizeof(buffer), "%d", expr->value);
        return clone_text(buffer);
    }

    if (expr->kind == NODE_ID) {
        return clone_text(expr->name);
    }

    left = generate_expr_tac(expr->left);
    right = generate_expr_tac(expr->right);
    result = new_temp();

    switch (expr->op) {
    case OP_ADD:
        op = TAC_ADD;
        break;
    case OP_SUB:
        op = TAC_SUB;
        break;
    case OP_MUL:
        op = TAC_MUL;
        break;
    case OP_DIV:
        op = TAC_DIV;
        break;
    case OP_LT:
        op = TAC_LT;
        break;
    case OP_GT:
        op = TAC_GT;
        break;
    case OP_EQ:
        op = TAC_EQ;
        break;
    case OP_NE:
        op = TAC_NE;
        break;
    default:
        op = TAC_ADD;
        break;
    }

    emit_tac(op, result, left, right);
    return result;
}

static void generate_stmt_tac(ASTNode *stmt)
{
    char *rhs;
    char *cond;
    char *false_label;
    char *end_label;
    char *start_label;

    if (!stmt) {
        return;
    }

    switch (stmt->kind) {
    case NODE_ASSIGN:
        rhs = generate_expr_tac(stmt->left);
        emit_tac(TAC_ASSIGN, stmt->name, rhs, "");
        break;
    case NODE_BLOCK:
        generate_stmt_list_tac(stmt->left);
        break;
    case NODE_IF:
        cond = generate_expr_tac(stmt->left);
        false_label = new_label();
        emit_tac(TAC_IF_FALSE_GOTO, false_label, cond, "");
        generate_stmt_tac(stmt->right);
        if (stmt->third) {
            end_label = new_label();
            emit_tac(TAC_GOTO, end_label, "", "");
            emit_tac(TAC_LABEL, false_label, "", "");
            generate_stmt_tac(stmt->third);
            emit_tac(TAC_LABEL, end_label, "", "");
        } else {
            emit_tac(TAC_LABEL, false_label, "", "");
        }
        break;
    case NODE_WHILE:
        start_label = new_label();
        false_label = new_label();
        emit_tac(TAC_LABEL, start_label, "", "");
        cond = generate_expr_tac(stmt->left);
        emit_tac(TAC_IF_FALSE_GOTO, false_label, cond, "");
        generate_stmt_tac(stmt->right);
        emit_tac(TAC_GOTO, start_label, "", "");
        emit_tac(TAC_LABEL, false_label, "", "");
        break;
    default:
        break;
    }
}

static void generate_stmt_list_tac(ASTNode *stmt)
{
    ASTNode *cursor = stmt;

    while (cursor) {
        generate_stmt_tac(cursor);
        cursor = cursor->next;
    }
}

static void generate_program_tac(ASTNode *program)
{
    reset_codegen();
    temp_counter = 1;
    label_counter = 1;
    if (program) {
        generate_stmt_list_tac(program->right);
    }
}

static void free_ast(ASTNode *node)
{
    if (!node) {
        return;
    }

    free_ast(node->left);
    free_ast(node->right);
    free_ast(node->third);
    free_ast(node->next);
    free(node->name);
    free(node);
}

void yyerror(const char *s)
{
    (void)s;
    syntax_ok = 0;
    printf("Syntax error: input does not match the Toy-C grammar.\n");
}

int main(void)
{
    TacInstr optimized_code[MAX_TAC];
    int optimized_count;

    if (yyparse() != 0 || !syntax_ok || !root) {
        print_lexical_phase();
        print_syntax_phase();
        free_ast(root);
        return EXIT_FAILURE;
    }

    print_lexical_phase();
    print_syntax_phase();

    if (!run_semantic_analysis(root)) {
        free_ast(root);
        return EXIT_FAILURE;
    }

    print_symbol_table_phase();

    generate_program_tac(root);
    print_tac(get_tac_buffer(), get_tac_count(), "INTERMEDIATE CODE (THREE ADDRESS CODE)");

    optimized_count = optimize_tac(get_tac_buffer(), get_tac_count(), optimized_code);
    print_tac(optimized_code, optimized_count, "OPTIMIZED THREE ADDRESS CODE");

    generate_target_code(optimized_code, optimized_count);

    free_ast(root);
    return EXIT_SUCCESS;
}
