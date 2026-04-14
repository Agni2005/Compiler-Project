CC = cc
YACC = bison -y -d
LEX = flex
CFLAGS = -Wall -Wextra -Wno-unused-function -std=gnu11

all: parser

parser: y.tab.c lex.yy.c codegen.c symbol_table.c optimizer.c
	$(CC) $(CFLAGS) y.tab.c lex.yy.c codegen.c symbol_table.c optimizer.c -o parser

y.tab.c y.tab.h: parser.y
	$(YACC) parser.y

lex.yy.c: lexer.l y.tab.h
	$(LEX) lexer.l

test: parser
	@for file in test1.tc test2.tc test3.tc test4.tc test5.tc; do \
		echo "===== $$file ====="; \
		./parser < $$file; \
	done

clean:
	rm -f parser lex.yy.c y.tab.c y.tab.h y.output parser.output parser.tab.c parser.tab.h

.PHONY: all test clean
