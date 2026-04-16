# Compilers Lab
## Agnidipto Banik, 2301020 and Aryan Agarwal, 2301048
## Mini Compiler for Toy-C Report

This project implements a small Toy-C compiler using `flex + bison + C`.
It accepts a toy C-like language, builds an AST, performs semantic checks, generates three-address code, optimizes the TAC, and prints target code.

## Supported Toy-C Features (as given in assignment)

- Variable declarations using `int`
- Assignment statements
- Arithmetic expressions: `+`, `-`, `*`, `/`
- Relational expressions: `<`, `>`, `==`, `!=`
- Control flow: `if`, `if-else`, `while`
- Nested blocks with `{ ... }`

## Overall Pipeline

The compiler works in six stages: lexical analysis, syntax analysis with AST construction, semantic analysis with symbol-table checks, three-address code generation, local optimization, and target-code generation.

---

## Architecture

The project is organized as a small compiler pipeline built around `flex`, `bison`, and C. `lexer.l` handles tokenization, `parser.y` builds the AST and drives syntax analysis, `symbol_table.c` manages declaration checks, `optimizer.c` performs local TAC optimizations, and `codegen.c` emits both three-address code and ToyRISC-style target code.

## Core Grammar

The grammar in `parser.y` accepts a program as `decls stmts`, where declarations are introduced with `int` and can list multiple identifiers. Statements include assignment, `if`, `if-else`, `while`, and nested blocks. Expressions support the usual precedence for `+`, `-`, `*`, and `/`, along with relational operators `<`, `>`, `==`, and `!=`.

## Parser

The parser is a LALR(1) parser, which is the default parser style for this setup. It reduces the input into a linked AST, creating nodes for the program, declarations, blocks, assignments, conditionals, loops, literals, identifiers, and binary operations, then passes the tree to semantic analysis. If parsing succeeds, the main flow continues through symbol-table validation, TAC generation, optimization, and target-code emission.

---

## Semantic, TAC, and Target Rules

Semantic analysis initializes the symbol table, rejects redeclarations, and reports use-before-declaration errors by checking every identifier in assignments, expressions, `if`, `while`, and nested blocks. After a successful check, the table is printed in declaration order.

TAC generation turns every non-trivial expression into a temporary variable (t1, t2, etc.), emits one instruction per arithmetic or relational operator, lowers assignments directly, and uses labels plus `ifFalse` and `goto` for `if` and `while` control flow.

The target generator maps optimized TAC to RISC style code: constants use `LOADI`, variables use `LOAD`, arithmetic and comparisons use the matching register instructions, and branches become `JZ` and `JMP`.

---

## Optimization Rules

The optimizer keeps TAC local and safe by propagating constants, folding constant expressions, applying simple algebraic identities, reusing identical expressions in straight-line code, and clearing optimization state at labels and branches.

## Helper Functions

### Parser and AST Helpers

- `alloc_node`: allocates and zero-initializes a new AST node.
- `clone_text`: duplicates a string so AST and token data own their copies.
- `append_node`: appends a node to the end of a linked list.
- `make_program`: builds the root program node from declarations and statements.
- `make_decl`: creates a declaration node for one variable name.
- `make_block`: wraps a statement list inside a block node.
- `make_assign`: creates an assignment node with a left-hand name and expression.
- `make_if`: creates an `if` node with optional `else` branch.
- `make_while`: creates a `while` node with condition and body.
- `make_num`: creates a numeric literal node.
- `make_id`: creates an identifier node.
- `make_binop`: creates a binary-operation node for arithmetic or comparison.

### Phase and Semantic Helpers

- `record_token`: stores each recognized token and lexeme for lexical output.
- `print_lexical_phase`: prints the token log collected during scanning.
- `print_syntax_phase`: prints whether parsing succeeded.
- `check_expr`: verifies that identifiers inside expressions were declared.
- `check_stmt`: checks one statement for semantic validity.
- `check_stmt_list`: walks a linked list of statements and checks each one.
- `run_semantic_analysis`: fills the symbol table, checks the whole program, and reports success or failure.
- `print_symbol_table_phase`: prints the final symbol table.

### TAC Helpers

- `new_temp`: creates a fresh temporary name like `t1` or `t2`.
- `new_label`: creates a fresh label name like `L1` or `L2`.
- `generate_expr_tac`: lowers one expression into TAC and returns the result name.
- `generate_stmt_tac`: lowers one statement into TAC.
- `generate_stmt_list_tac`: lowers a linked list of statements into TAC.
- `generate_program_tac`: resets TAC state and generates code for the whole program.
- `free_ast`: recursively frees the full AST.

### Support Helpers in Other Files

- `reset_codegen`: clears the TAC buffer before generating a new program.
- `emit_tac`: appends one TAC instruction to the internal buffer.
- `get_tac_buffer`: returns the current TAC array.
- `get_tac_count`: returns how many TAC instructions were emitted.
- `print_tac`: prints TAC in a readable, numbered phase format.
- `generate_target_code`: converts TAC into ToyRISC-style assembly.
- `optimize_tac`: performs local optimization over the TAC list.
- `init_table`: clears the symbol table before semantic analysis.
- `add_var`: inserts a new variable name into the symbol table.
- `find_var`: checks whether a variable name already exists in the symbol table.
- `show_table`: prints all declared variables with type `int`.
