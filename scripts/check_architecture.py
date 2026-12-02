"""Check Rabbit's static first-party module dependencies. Run from the repository root."""
import argparse
import re
import sys
from graphlib import CycleError, TopologicalSorter
from pathlib import Path


# AHK names are case-insensitive. Only enforce direct use of project-prefixed
# symbols; generic names such as Rect can also denote locals or GUI properties.
SYMBOL = r"Rabbit\w*"
DEFINITION = re.compile(
    rf"^(?:class\s+({SYMBOL})\b|global\s+({SYMBOL})\s*:=|({SYMBOL})\([^()]*\)\s*(?:\{{|=>))", re.I | re.M
)
REFERENCE = re.compile(rf"(?<![\w.])({SYMBOL})\b", re.I)
BLOCK_COMMENT = re.compile(r"^[ \t]*/\*.*?^[ \t]*\*/", re.M | re.S)
INCLUDE = re.compile(r"^[ \t]*#Include(?:Again)?[ \t]+(.+)", re.I | re.M)
# Backtick escapes the following character inside either kind of quoted string.
NON_CODE = re.compile(r'''(?m)"(?:\x60.|[^"\n])*"|'(?:\x60.|[^'\n])*'|(?:^|(?<=\s));[^\n]*''')


def read_modules(root):
    entry = root / "Rabbit.ahk"
    files = [entry, *sorted((root / "Lib").glob("*.ahk"))]
    files = [p for p in files if p.name != "RabbitCompiledResources.ahk"]
    edges, references, owners = {}, {}, {}
    errors = []
    for path in files:
        name = path.relative_to(root).as_posix()
        if not path.name.startswith("Rabbit"):
            errors.append(f"{name}: first-party module names must start with Rabbit")
        source = BLOCK_COMMENT.sub("", path.read_text(encoding="utf-8-sig"))
        edges[name] = set()
        for argument in INCLUDE.findall(source):
            target = re.split(r"\s+;", argument, maxsplit=1)[0].strip()
            if target.startswith("<") and target.endswith(">"):
                dest = root / "Lib" / (target[1:-1] + ".ahk")
            else:
                dest = path.parent / target.replace("\\", "/")
            dest = dest.resolve()
            if not dest.is_relative_to(root):
                errors.append(f"{name}: include outside repository: {target}")
                continue
            if not dest.is_file():
                errors.append(f"{name}: missing include {target}")
            edges[name].add(dest.relative_to(root).as_posix())

        source = NON_CODE.sub(" ", INCLUDE.sub("", source))
        references[name] = {match.casefold() for match in REFERENCE.findall(source)}
        for groups in DEFINITION.findall(source):
            symbol = next(value for value in groups if value)
            key = symbol.casefold()
            references[name].discard(key)
            if key in owners:
                errors.append(f"{symbol}: defined in both {owners[key][0]} and {name}")
            owners[key] = (name, symbol)
    return edges, references, owners, errors


def check(root):
    edges, references, owners, errors = read_modules(root)
    for name, used in references.items():
        for key in sorted(used & owners.keys()):
            owner, symbol = owners[key]
            if owner != name and owner not in edges[name]:
                errors.append(f"{name}: include {owner} directly for {symbol}")
    try:
        tuple(TopologicalSorter(edges).static_order())
    except CycleError as error:
        errors.append("Include cycle: " + " -> ".join(error.args[1]))
    return edges, errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dot", action="store_true", help="print the module graph in Graphviz DOT format")
    options = parser.parse_args()
    edges, errors = check(Path.cwd())
    if errors:
        for error in sorted(errors):
            print(error, file=sys.stderr)
        return 1
    if options.dot:
        print("digraph Rabbit {")
        for name, targets in edges.items():
            print(f'  "{name}";')
            for target in sorted(targets):
                print(f'  "{name}" -> "{target}";')
        print("}")
    else:
        print(f"Checked {len(edges)} first-party files and {sum(map(len, edges.values()))} direct includes.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
