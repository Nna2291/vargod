#!/usr/bin/env python3
"""Produce lexical Halstead metrics for Kotlin functions and source files."""
from __future__ import annotations

import argparse
import json
import math
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOKEN = re.compile(
    r"(?P<comment>//[^\n]*|/\*[\s\S]*?\*/)|"
    r"(?P<string>\"\"\"[\s\S]*?\"\"\"|\"(?:\\.|[^\"\\])*\"|'(?:\\.|[^'\\])*')|"
    r"(?P<identifier>[A-Za-z_$][\w$]*)|(?P<number>\d+(?:\.\d+)?)|"
    r"(?P<operator>===|!==|==|!=|<=|>=|&&|\|\||\?\.|\?:|!!|\+=|-=|\*=|/=|%=|\.\.|\+\+|--|[^\s])"
)
FUNCTION = re.compile(
    r"\bfun\s+(?:<[^>]+>\s*)?(?:[A-Za-z_$][\w$]*\.)*([A-Za-z_$][\w$]*)\s*(?:<[^>]+>\s*)?\("
)
OPERATOR_WORDS = {
    "if", "else", "when", "for", "while", "do", "try", "catch", "finally",
    "throw", "return", "break", "continue", "is", "in", "as", "&&", "||",
    "?", ":", "..", "?.", "?:", "!!", "=", "+=", "-=", "*=", "/=", "%=",
    "==", "!=", "===", "!==", "<", ">", "<=", ">=", "+", "-", "*", "/",
    "%", "++", "--", "!", "!in", "!is", "->", "::",
}
NON_OPERAND_KEYWORDS = {
    "fun", "class", "object", "interface", "typealias", "val", "var", "package",
    "import", "public", "private", "protected", "internal", "open", "abstract",
    "final", "override", "lateinit", "const", "suspend", "inline", "infix",
    "operator", "tailrec", "external", "expect", "actual", "companion", "data",
    "enum", "annotation", "sealed", "value", "reified", "vararg", "crossinline",
    "noinline", "out", "where", "by", "constructor", "init", "this", "super",
}


def lex(source: str):
    items = []
    for match in TOKEN.finditer(source):
        kind = match.lastgroup
        value = match.group()
        if kind == "comment":
            continue
        if kind == "string":
            items.append(("operand", "<string>", match.start(), match.end()))
        elif kind == "number":
            items.append(("operand", value, match.start(), match.end()))
        elif kind == "identifier":
            if value in OPERATOR_WORDS:
                items.append(("operator", value, match.start(), match.end()))
            elif value in NON_OPERAND_KEYWORDS:
                continue
            else:
                items.append(("operand", value, match.start(), match.end()))
        elif value in OPERATOR_WORDS:
            items.append(("operator", value, match.start(), match.end()))
        elif value in {"(", ")", "{", "}"}:
            items.append(("delimiter", value, match.start(), match.end()))
    return items


def halstead(tokens):
    operators = Counter(value for kind, value, _, _ in tokens if kind == "operator")
    operands = Counter(value for kind, value, _, _ in tokens if kind == "operand")
    n1, n2 = len(operators), len(operands)
    N1, N2 = sum(operators.values()), sum(operands.values())
    vocabulary = n1 + n2
    length = N1 + N2
    volume = length * math.log2(vocabulary) if vocabulary > 1 else 0.0
    difficulty = (n1 / 2) * (N2 / n2) if n2 else 0.0
    return {
        "distinct_operators": n1,
        "distinct_operands": n2,
        "total_operators": N1,
        "total_operands": N2,
        "vocabulary": vocabulary,
        "length": length,
        "volume": round(volume, 3),
        "difficulty": round(difficulty, 3),
        "effort": round(volume * difficulty, 3),
    }


def function_spans(source: str, tokens):
    by_start = {start: index for index, (_, _, start, _) in enumerate(tokens)}
    for match in FUNCTION.finditer(source):
        start = match.start()
        token_index = by_start.get(start)
        if token_index is None:
            token_index = next((i for i, token in enumerate(tokens) if token[2] >= start), None)
        if token_index is None:
            continue
        # Find the signature's closing parenthesis, then the body opener.
        name = match.group(1)
        open_paren = next((i for i in range(token_index, len(tokens)) if tokens[i][1] == "("), None)
        if open_paren is None:
            continue
        depth = 0
        close_paren = None
        for i in range(open_paren, len(tokens)):
            value = tokens[i][1]
            if value == "(":
                depth += 1
            elif value == ")":
                depth -= 1
                if depth == 0:
                    close_paren = i
                    break
        if close_paren is None:
            continue
        opener = next((i for i in range(close_paren + 1, len(tokens)) if tokens[i][1] in ("{", "=")), None)
        if opener is None:
            continue
        if tokens[opener][1] == "=":
            end = source.find("\n", tokens[opener][3])
            end = len(source) if end < 0 else end
            body = [token for token in tokens if tokens[opener][3] <= token[2] < end]
        else:
            brace_depth = 0
            end_index = None
            for i in range(opener, len(tokens)):
                if tokens[i][1] == "{":
                    brace_depth += 1
                elif tokens[i][1] == "}":
                    brace_depth -= 1
                    if brace_depth == 0:
                        end_index = i
                        break
            if end_index is None:
                continue
            body = tokens[opener + 1:end_index]
        body = [token for token in body if token[0] in ("operator", "operand")]
        yield name, start, halstead(body), body


def collect_files():
    for path in sorted(ROOT.rglob("*.kt")):
        if any(part in {"build", ".gradle", "node_modules"} for part in path.parts):
            continue
        yield path


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", default="static-analysis/halstead-metrics.json")
    parser.add_argument("--check", action="store_true", help="exit non-zero when a function's lexical CC exceeds the limit")
    parser.add_argument("--max-cc", type=int, default=10)
    args = parser.parse_args()
    report = {"method": "Halstead; Kotlin token-based lexical counts", "functions": [], "files": []}
    violations = []
    for path in collect_files():
        source = path.read_text(encoding="utf-8")
        tokens = lex(source)
        file_metrics = halstead(tokens)
        report["files"].append({"file": str(path.relative_to(ROOT)), **file_metrics})
        for name, start, metrics, body in function_spans(source, tokens):
            decisions = sum(1 for kind, value, _, _ in body if kind == "operator" and value in {"if", "for", "while", "catch", "&&", "||", "?", "when"})
            complexity = 1 + decisions
            item = {
                "file": str(path.relative_to(ROOT)),
                "line": source.count("\n", 0, start) + 1,
                "function": name,
                "cyclomatic_complexity_lexical": complexity,
                **metrics,
            }
            report["functions"].append(item)
            if complexity > args.max_cc:
                violations.append(item)
    report["functions"].sort(key=lambda item: (-item["cyclomatic_complexity_lexical"], -item["volume"], item["file"], item["line"]))
    report["files"].sort(key=lambda item: (-item["volume"], item["file"]))
    output = ROOT / args.output
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Kotlin files: {len(report['files'])}; functions: {len(report['functions'])}; Halstead JSON: {output.relative_to(ROOT)}")
    print("Highest lexical cyclomatic complexity:")
    for item in report["functions"][:10]:
        print(f"  CC {item['cyclomatic_complexity_lexical']:>2}  {item['file']}:{item['line']} {item['function']} (Halstead V={item['volume']})")
    if args.check and violations:
        print(f"FAIL: {len(violations)} function(s) exceed lexical CC {args.max_cc}; Detekt also enforces the authoritative threshold.")
        raise SystemExit(1)
    print(f"PASS: no lexical CC above {args.max_cc}; Detekt enforces the configured cyclomatic-complexity limit.")


if __name__ == "__main__":
    main()
