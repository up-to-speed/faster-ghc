"""Turns parsers made by happy into tables for fhc.haskell.Automaton.

    happy-1.20.1.1 Parser.y -o P.hs        (no -a, -g or -c)
    python3 -I tools/gen_lalr.py NAMESPACE "WHAT IT IS" NAME=P.hs .. > src/x/grammar.blood

The tokens of all the parsers must be declared in the same order.
"""
import re
import sys


def read(path):
    text = open(path).read()
    actions = {}
    for m in re.finditer(r"^action_(\d+) (\(\d+\)|_) = (.*)$", text, re.M):
        state, symbol, act = int(m[1]), m[2], m[3]
        row = actions.setdefault(state, {})
        key = None if symbol == "_" else int(symbol[1:-1])
        if m2 := re.match(r"happy(?:Shift|Goto) action_(\d+)$", act):
            row[key] = ("shift", int(m2[1]))
        elif m2 := re.match(r"happyReduce_(\d+)$", act):
            row[key] = ("reduce", int(m2[1]))
        elif act == "happyAccept":
            row[key] = ("accept", 0)
        elif act.startswith("happyFail"):
            assert key is None or row.get(key) is None
        else:
            raise SystemExit(f"{path}: {m[0]}")
    rules = {}
    for m in re.finditer(r"^happyReduce_(\d+) = (happySpecReduce_(\d)|happyReduce (\d+)|happyMonadReduce (\d+)) +(\d+) ", text, re.M):
        rules[int(m[1])] = (int(m[6]), int(next(g for g in (m[3], m[4], m[5]) if g is not None)))
    assert sorted(rules) == list(range(1, len(rules) + 1)) and sorted(actions) == list(range(len(actions)))
    end = int(re.search(r"action (\d+) \1 (?:tk|notHappyAtAll)", text)[1])
    first = min(int(n) for n in re.findall(r"-> cont (\d+);", text))
    return actions, rules, first, end


def array(name, kind, values, doc):
    out = [f"/// {doc}", f"priv const {name}: [{kind}; {len(values)}] = ["]
    line = "   "
    for v in values:
        if len(line) + len(str(v)) > 116:
            out.append(line)
            line = "   "
        line += f" {v},"
    out += [line, "]", ""]
    return out


def main():
    namespace, what, *parsers = sys.argv[1:]
    out = [f"/// {what}", "/// Made by tools/gen_lalr.py.", f"namespace {namespace}", ""]
    for arg in parsers:
        name, path = arg.split("=", 1)
        actions, rules, first, end = read(path)
        states = len(actions)
        rows, cells, defaults = [0], [], []
        for state in range(states):
            row = actions[state]
            kind, rule = row.pop(None, ("reduce", 0))
            assert kind == "reduce"
            defaults.append(rule)
            for symbol, (kind, n) in sorted(row.items()):
                code = {"shift": n, "reduce": states + n, "accept": 0}[kind]
                cells.append(symbol << 16 | code)
            rows.append(len(cells))
        out += array(f"{name}_ROWS", "u16", rows, "Where each state's cells start")
        out += array(f"{name}_CELLS", "u32", cells, "A symbol times 65536, plus the state to enter, or the number of states plus the rule to reduce by, or 0 to accept")
        out += array(f"{name}_DEFAULTS", "u16", defaults, "The rule each state reduces by for other tokens, or 0 for an error")
        out += array(f"{name}_RULES", "u16", [0, 0] + [x for r in sorted(rules) for x in rules[r]], "The symbol each rule makes, and how many it takes")
        out += [f"/// The number of the first token, and of the end of the input", f"priv const {name}_FIRST_TOKEN: u64 = {first}", f"priv const {name}_END: u64 = {end}", ""]
    print("\n".join(out[:-1]))


main()
