%option noyywrap

%{
typedef struct ASTNode ASTNode;

#include "y.tab.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

void record_token(const char *token, const char *lexeme);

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
%}

%%
"int"                   { record_token("INT", yytext); return INT; }
"if"                    { record_token("IF", yytext); return IF; }
"else"                  { record_token("ELSE", yytext); return ELSE; }
"while"                 { record_token("WHILE", yytext); return WHILE; }

"=="                    { record_token("EQ", yytext); return EQ; }
"!="                    { record_token("NE", yytext); return NE; }
">"                     { record_token("GT", yytext); return GT; }
"<"                     { record_token("LT", yytext); return LT; }

"+"                     { record_token("ADD", yytext); return ADD; }
"-"                     { record_token("SUB", yytext); return SUB; }
"*"                     { record_token("MUL", yytext); return MUL; }
"/"                     { record_token("DIV", yytext); return DIV; }

"="                     { record_token("ASSIGN", yytext); return ASSIGN; }
";"                     { record_token("SEMI", yytext); return SEMI; }
","                     { record_token("COMMA", yytext); return COMMA; }
"("                     { record_token("LP", yytext); return LP; }
")"                     { record_token("RP", yytext); return RP; }
"{"                     { record_token("LB", yytext); return LB; }
"}"                     { record_token("RB", yytext); return RB; }

[0-9]+                  {
                            record_token("NUM", yytext);
                            yylval.num = atoi(yytext);
                            return NUM;
                        }

[a-zA-Z_][a-zA-Z0-9_]*  {
                            record_token("ID", yytext);
                            yylval.str = clone_text(yytext);
                            return ID;
                        }

[ \t\r\n]+              ;

.                       {
                            record_token("UNKNOWN", yytext);
                            return yytext[0];
                        }

%%
