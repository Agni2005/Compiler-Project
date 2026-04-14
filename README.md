# Mini Compiler for Toy-C

This project implements a Toy-C compiler using `lex + yacc + C` and shows the output of every major compiler phase:

1. Lexical analysis
2. Syntax analysis
3. Semantic analysis
4. Three-address code generation
5. Basic optimization
6. Target code generation

## Supported Toy-C Features

- `int` declarations
- Arithmetic expressions: `+`, `-`, `*`, `/`
- Relational expressions: `<`, `>`, `==`, `!=`
- Statements: assignment, `if-else`, `while`
- Blocks with `{ ... }`

## Target ISA

The generated target code uses a simple hypothetical RISC-like ISA named `ToyRISC`.

- Registers: `R1`, `R2`, `R3`, `R4`
- Data movement: `LOAD`, `LOADI`, `STORE`
- Arithmetic: `ADD`, `SUB`, `MUL`, `DIV`
- Comparison: `CMP_LT`, `CMP_GT`, `CMP_EQ`, `CMP_NE`
- Control flow: `JZ`, `JMP`

## Optimization Implemented

- Constant folding
- Constant propagation in straight-line code
- Algebraic simplification such as `x + 0`, `x * 1`, `x * 0`, `x / 1`
- Local common subexpression reuse in straight-line segments

## Build

```bash
make
```

## Run

```bash
./parser < test1.tc
```

## Run All Sample Tests

```bash
make test
```
