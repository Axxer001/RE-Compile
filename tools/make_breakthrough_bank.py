import json, os, subprocess, sys, tempfile, shutil, re
# Breakthrough Chanting's problem bank [Sir, 2026-11-30; docs/plan-breakthrough-chanting.md §8]: hand-written
# problems, about 10 per depth band, each tagged with the Grimoire pages it covers. The player writes the whole
# program; scripts/core/cpp_interpreter.gd checks it in game.
#   python tools/make_breakthrough_bank.py data/puzzles/breakthrough.json
# For every problem: the reference solution and each hidden value set are compiled and run with
# `g++ -std=c++17 -Wall -Werror`; their outputs become the bank's expected outputs. A set of wrong answers is
# compiled too and its verdicts recorded. The simulation suite (test_breakthrough.gd) runs the interpreter on all
# of it and fails on any disagreement with g++: the build gate.
# Pages: main_function (MAIN), cout_revelation (COUT), scorch_and_burn (CIN: the first program), int_initialized_blast
# (INT), bool_barrier (BOOL) are the start pages; variable_medical_reserve (VARIABLE), double_initialized_strike
# (DOUBLE), char_rune_amplification (CHAR), string_curse_of_ra (STRING), const_life_drain (CONST) lie on the map.
# The pages teach no if, no loops, no input; values are printed with separate couts unless a page shows chaining.

MAIN, COUT, CIN, INT, BOOL = "main_function", "cout_revelation", "scorch_and_burn", "int_initialized_blast", "bool_barrier"
VAR, DBL, CHR, STR, CON = "variable_medical_reserve", "double_initialized_strike", "char_rune_amplification", "string_curse_of_ra", "const_life_drain"

def lit(t, v):
    if t == "string": return '"%s"' % v
    if t == "char": return "'%s'" % v
    if t == "bool": return "true" if v else "false"
    return repr(v)

def P(pid, band, title, pages, task, vars_, body, hidden=(), const=()):
    """vars_: [(type, name, value)] the problem's declared values; body: the solution's lines after the
    declarations; const: names declared const. A problem that prints a bool starts with cout << boolalpha; [Sir,
    2026-12-01]: the screen shows true / false, as the code on screen says."""
    if any(t == "bool" for (t, _, _) in vars_) or any(b.startswith("bool ") for b in body):
        body = ["cout << boolalpha;"] + list(body)
    return {"id": pid, "band": band, "title": title, "pages": list(pages), "task": list(task),
        "vars": [{"type": t, "name": n, "value": v, "const": n in const} for (t, n, v) in vars_],
        "body": list(body), "hidden": [dict(h) for h in hidden]}

BANK = [
 # ---- depth 2-3: 2 or 3 topics, owned pages only (the start pages, or map pages already unlocked) ----
 P("seal_count", "2-3", "The First Seal", [COUT, INT],
   ["Declare the int below.", "Print it with cout."], [("int", "seals", 3)],
   ["cout << seals;"], hidden=[{"seals": 7}, {"seals": 12}]),
 P("vital_pair", "2-3", "Twin Sigils", [COUT, INT],
   ["Declare both ints below.", "Print hp, then a space, then mp: one cout for each."], [("int", "hp", 90), ("int", "mp", 40)],
   ['cout << hp;', 'cout << " ";', 'cout << mp;'], hidden=[{"hp": 15, "mp": 100}, {"hp": 1000, "mp": 0}]),
 P("open_gate", "2-3", "The Open Gate", [COUT, BOOL],
   ["Declare the bool below.", "Print it (a bool prints as 1 or 0)."], [("bool", "open", True)],
   ["cout << open;"], hidden=[{"open": False}]),
 P("gate_lit", "2-3", "Lamplit Gate", [COUT, INT, BOOL],
   ["Declare the int and the bool below.", "Print gate, a space, then lit."], [("int", "gate", 5), ("bool", "lit", False)],
   ['cout << gate;', 'cout << " ";', 'cout << lit;'], hidden=[{"gate": 9, "lit": True}, {"gate": 0, "lit": False}]),
 P("first_words", "2-3", "The First Words", [MAIN, COUT], # [2026-11-30] the skeleton is prefilled: MAIN only as a mention; CIN (cin) isn't used
   ["Write a whole program: #include <iostream>, main, and return 0.", "It prints exactly: The seal breaks."], [],
   ['cout << "The seal breaks.";']),
 P("wave_depth", "2-3", "Depth Before Wave", [COUT, INT],
   ["Declare both ints below.", "Print wave first, a space, then depth."], [("int", "depth", 2), ("int", "wave", 4)],
   ['cout << wave;', 'cout << " ";', 'cout << depth;'], hidden=[{"depth": 7, "wave": 1}, {"depth": 30, "wave": 12}]),
 P("named_foe", "2-3", "The Named Foe", [COUT, STR],
   ["Declare the string below.", "Print it."], [("string", "foe", "Forest Ghoul")],
   ["cout << foe;"], hidden=[{"foe": "Kostas Mortus"}, {"foe": "Sprite"}]),
 P("rune_mark", "2-3", "Rune Mark", [COUT, CHR],
   ["Declare the char below.", "Print it."], [("char", "rune", "K")],
   ["cout << rune;"], hidden=[{"rune": "M"}, {"rune": "Z"}]),
 P("power_line", "2-3", "Measured Power", [COUT, DBL],
   ["Declare the double below.", "Print it."], [("double", "power", 1.25)],
   ["cout << power;"], hidden=[{"power": 2.5}, {"power": 0.04}]),
 P("reserve_moves", "2-3", "The Shifting Reserve", [COUT, VAR, INT],
   ["Declare the int below and print it.", "Then assign reserve = 8; and print a space and reserve again."], [("int", "reserve", 5)],
   ['cout << reserve;', 'reserve = 8;', 'cout << " ";', 'cout << reserve;'], hidden=[{"reserve": 2}, {"reserve": 40}]),
 P("fixed_range", "2-3", "Fixed Range", [COUT, CON],
   ["Declare the const below.", "Print it."], [("int", "RANGE", 12)],
   ["cout << RANGE;"], hidden=[{"RANGE": 30}, {"RANGE": 5}], const=["RANGE"]),
 # ---- depth 4: 2-4 topics; each topic 10% likely an unowned page on the map ----
 P("foe_length", "4", "Measure the Foe", [COUT, STR, INT],
   ["Declare the string and the int below.", "Print foe's length, a space, then hits."], [("string", "foe", "Blighted Sprite"), ("int", "hits", 4)],
   ['cout << foe.length();', 'cout << " ";', 'cout << hits;'], hidden=[{"foe": "Ghoul", "hits": 9}, {"foe": "Kostas Mortus", "hits": 0}]),
 P("rune_match", "4", "Matching Rune", [COUT, CHR, BOOL],
   ["Declare the char below.", "Declare bool match = rune == 'K';", "Print match."], [("char", "rune", "K")],
   ["bool match = rune == 'K';", "cout << match;"], hidden=[{"rune": "M"}, {"rune": "B"}]),
 P("beam_power", "4", "Beam and Power", [COUT, INT, DBL],
   ["Declare the int and the double below.", "Print beams, a space, then power."], [("int", "beams", 3), ("double", "power", 2.5)],
   ['cout << beams;', 'cout << " ";', 'cout << power;'], hidden=[{"beams": 5, "power": 0.75}, {"beams": 1, "power": 10.0}]),
 P("two_names", "4", "Two Names", [COUT, STR],
   ["Declare both strings below.", "Print first, a space, then second: a cout for each."], [("string", "first", "Blighted"), ("string", "second", "Sprite")],
   ['cout << first;', 'cout << " ";', 'cout << second;'], hidden=[{"first": "Forest", "second": "Ghoul"}, {"first": "Kostas", "second": "Mortus"}]),
 P("drain_rate", "4", "Rate of the Drain", [COUT, CON, DBL],
   ["Declare the const double below.", "Print it."], [("double", "DRAIN", 0.04)],
   ['cout << DRAIN;'], hidden=[{"DRAIN": 0.5}, {"DRAIN": 1.25}], const=["DRAIN"]),
 P("grade_change", "4", "Rank Ascends", [COUT, VAR, CHR],
   ["Declare the char below and print it.", "Then assign grade = 'D'; and print grade again (no space)."], [("char", "grade", "E")],
   ['cout << grade;', "grade = 'D';", 'cout << grade;'], hidden=[{"grade": "C"}, {"grade": "S"}]),
 P("lost_fraction", "4", "The Lost Fraction", [COUT, INT, DBL],
   ["Declare both below: the int keeps only the whole part.", "Print beams, a space, then exact."], [("int", "beams", 4.7), ("double", "exact", 4.7)],
   ['cout << beams;', 'cout << " ";', 'cout << exact;'], hidden=[{"beams": 2.9, "exact": 2.9}, {"beams": 7.25, "exact": 7.25}]),
 P("hunting_foe", "4", "Who Hunts", [COUT, STR, BOOL],
   ["Declare the string and the bool below.", "Print foe, a space, then hunting."], [("string", "foe", "Ghoul"), ("bool", "hunting", True)],
   ['cout << foe;', 'cout << " ";', 'cout << hunting;'], hidden=[{"foe": "Sprite", "hunting": False}, {"foe": "Mortus", "hunting": True}]),
 P("first_letter", "4", "The First Letter", [COUT, STR, CHR],
   ["Declare the string and the char below.", "Print first, a space, then word's length."], [("string", "word", "Ghoul"), ("char", "first", "G")],
   ['cout << first;', 'cout << " ";', 'cout << word.length();'], hidden=[{"word": "Sprite", "first": "S"}, {"word": "Mortus", "first": "M"}]),
 P("level_up", "4", "Level Rising", [COUT, VAR, DBL],
   ["Declare the double below and print it.", "Then assign level = 1.25; and print a space and level."], [("double", "level", 1.0)],
   ['cout << level;', 'level = 1.25;', 'cout << " ";', 'cout << level;'], hidden=[{"level": 0.5}, {"level": 3.75}]),
 # ---- depth 5: 2-5 topics; 20% unowned each ----
 P("second_seal", "5", "The Second Seal", [STR, INT, CHR, COUT],
   ["Declare exactly the three below.", "Print foe's length, a space, beams, a space, rune: a separate cout for each."], [("string", "foe", "Forest Ghoul"), ("int", "beams", 4.7), ("char", "rune", "K")],
   ['cout << foe.length();', 'cout << " ";', 'cout << beams;', 'cout << " ";', 'cout << rune;'], hidden=[{"foe": "Kostas Mortus", "beams": 2.9, "rune": "M"}, {"foe": "Sprite", "beams": 9.0, "rune": "Z"}]),
 P("spell_seconds", "5", "Seconds of the Drain", [CON, STR, COUT, INT],
   ["Declare the const int and the string below.", "Print spell, a space, then SECONDS."], [("int", "SECONDS", 5), ("string", "spell", "Life Drain")],
   ['cout << spell;', 'cout << " ";', 'cout << SECONDS;'], hidden=[{"SECONDS": 12, "spell": "Curse of Ra"}, {"SECONDS": 1, "spell": "Barrier"}], const=["SECONDS"]),
 P("rune_and_foe", "5", "Rune Against Foe", [CHR, BOOL, STR, COUT],
   ["Declare the char and the string below.", "Declare bool same = rune == 'M';", "Print foe's length, a space, then same."], [("char", "rune", "M"), ("string", "foe", "Mortus")],
   ["bool same = rune == 'M';", 'cout << foe.length();', 'cout << " ";', 'cout << same;'], hidden=[{"rune": "K", "foe": "Ghoul"}, {"rune": "M", "foe": "Kostas Mortus"}]),
 P("half_returns", "5", "Half Returns", [CON, DBL, COUT],
   ["Declare the const double and the double below.", "Print HEAL, a space, then dealt."], [("double", "HEAL", 0.5), ("double", "dealt", 400.0)],
   ['cout << HEAL;', 'cout << " ";', 'cout << dealt;'], hidden=[{"HEAL": 0.25, "dealt": 120.5}, {"HEAL": 1.0, "dealt": 7.75}], const=["HEAL"]),
 P("two_lengths", "5", "Measured Pair", [STR, INT, COUT],
   ["Declare the int and both strings below.", "Print count, a space, first's length, a space, second's length."], [("int", "count", 2), ("string", "first", "Blighted"), ("string", "second", "Sprite")],
   ['cout << count;', 'cout << " ";', 'cout << first.length();', 'cout << " ";', 'cout << second.length();'], hidden=[{"count": 5, "first": "Forest", "second": "Ghoul"}, {"count": 9, "first": "Kostas Mortus", "second": "Lich"}]),
 P("wave_open", "5", "Wave and Ward", [INT, BOOL, VAR, COUT],
   ["Declare the int and the bool below.", "Print wave, then open (no space).", "Then assign wave = 2; and print a space and wave."], [("int", "wave", 1), ("bool", "open", False)],
   ['cout << wave;', 'cout << open;', 'wave = 2;', 'cout << " ";', 'cout << wave;'], hidden=[{"wave": 6, "open": True}, {"wave": 0, "open": False}]),
 P("rune_shift", "5", "The Shifting Rune", [CHR, VAR, COUT],
   ["Declare the char below and print it.", "Then assign rune = 'Z'; print a space, then rune."], [("char", "rune", "A")],
   ['cout << rune;', "rune = 'Z';", 'cout << " ";', 'cout << rune;'], hidden=[{"rune": "Q"}, {"rune": "M"}]),
 P("five_marks", "5", "Five Marks", [STR, INT, DBL, CHR, COUT],
   ["Declare the four below.", "Print name, a space, level, a space, power, a space, mark: a cout for each."], [("string", "name", "Sprite"), ("int", "level", 3), ("double", "power", 1.5), ("char", "mark", "S")],
   ['cout << name;', 'cout << " ";', 'cout << level;', 'cout << " ";', 'cout << power;', 'cout << " ";', 'cout << mark;'], hidden=[{"name": "Ghoul", "level": 7, "power": 0.25, "mark": "G"}, {"name": "Mortus", "level": 12, "power": 3.0, "mark": "M"}]),
 P("fixed_name", "5", "The Fixed Name", [CON, STR, COUT],
   ["Declare the const string below.", "Print it, then a space, then its length."], [("string", "NAME", "Curse of Ra")],
   ['cout << NAME;', 'cout << " ";', 'cout << NAME.length();'], hidden=[{"NAME": "Ra"}, {"NAME": "Barrier of Light"}], const=["NAME"]),
 # ---- the Boss Node: 3-5 topics; 35% unowned each ----
 P("boss_ward", "boss", "The Necromancer's Ward", [STR, INT, CHR, COUT],
   ["Declare the three below.", "Print foe, a space, foe's length, a space, sigil, a space, then wards."], [("string", "foe", "Mortis"), ("int", "wards", 3), ("char", "sigil", "N")],
   ['cout << foe;', 'cout << " ";', 'cout << foe.length();', 'cout << " ";', 'cout << sigil;', 'cout << " ";', 'cout << wards;'], hidden=[{"foe": "Mortis the Necromancer", "wards": 9, "sigil": "X"}, {"foe": "Lich", "wards": 1, "sigil": "L"}]),
 P("boss_drain", "boss", "Drain of Souls", [CON, DBL, INT, COUT],
   ["Declare the const double and the int below.", "Print SOUL, a space, then souls."], [("double", "SOUL", 0.02), ("int", "souls", 4)],
   ['cout << SOUL;', 'cout << " ";', 'cout << souls;'], hidden=[{"SOUL": 0.35, "souls": 10}, {"SOUL": 1.5, "souls": 0}], const=["SOUL"]),
 P("boss_turned_chant", "boss", "The Turned Chant", [STR, VAR, BOOL, COUT],
   ["Declare the string and the bool below.", "Print chant, a space, then bound.", "Then assign chant = \"Soul Steal\"; and bound = !bound;", "Print a space, chant, a space, then bound."], [("string", "chant", "Soul Shackle"), ("bool", "bound", True)],
   ['cout << chant;', 'cout << " ";', 'cout << bound;', 'chant = "Soul Steal";', 'bound = !bound;', 'cout << " ";', 'cout << chant;', 'cout << " ";', 'cout << bound;'], hidden=[{"chant": "Call of the Undead", "bound": False}, {"chant": "Soul Field", "bound": True}]),
 P("boss_rune_check", "boss", "The Rune Gate", [CHR, BOOL, INT, COUT],
   ["Declare the char and the int below.", "Declare bool opens = key == 'R';", "Print opens, a space, then depth."], [("char", "key", "R"), ("int", "depth", 6)],
   ["bool opens = key == 'R';", 'cout << opens;', 'cout << " ";', 'cout << depth;'], hidden=[{"key": "Q", "depth": 2}, {"key": "R", "depth": 11}]),
 P("boss_measure", "boss", "Measure of the Undead", [STR, DBL, CON, COUT],
   ["Declare the string and the const double below.", "Print horde's length, a space, then RATE."], [("string", "horde", "Raised Undead"), ("double", "RATE", 0.6)],
   ['cout << horde.length();', 'cout << " ";', 'cout << RATE;'], hidden=[{"horde": "Ghouls", "RATE": 0.3}, {"horde": "Sprites and Ghouls", "RATE": 0.1}], const=["RATE"]),
 P("boss_truncate", "boss", "Whole and Broken", [INT, DBL, VAR, COUT],
   ["Declare both below: the int keeps only the whole part.", "Print shards, a space, mass.", "Then assign shards = 2; print a space, then shards."], [("int", "shards", 7.9), ("double", "mass", 7.9)],
   ['cout << shards;', 'cout << " ";', 'cout << mass;', 'shards = 2;', 'cout << " ";', 'cout << shards;'], hidden=[{"shards": 3.3, "mass": 3.3}, {"shards": 12.75, "mass": 12.75}]),
 P("boss_full", "boss", "The Full Breakthrough", [STR, INT, CHR, BOOL, COUT],
   ["Declare the four below.", "Print foe, a space, depth, a space, rune, a space, then awake."], [("string", "foe", "Mortis"), ("int", "depth", 6), ("char", "rune", "M"), ("bool", "awake", True)],
   ['cout << foe;', 'cout << " ";', 'cout << depth;', 'cout << " ";', 'cout << rune;', 'cout << " ";', 'cout << awake;'], hidden=[{"foe": "Kostas", "depth": 2, "rune": "K", "awake": False}, {"foe": "Ghoul", "depth": 9, "rune": "G", "awake": True}]),
 P("boss_const_name", "boss", "Name That Never Changes", [CON, STR, CHR, COUT],
   ["Declare the const string and the char below.", "Print TITLE, a space, mark, a space, TITLE's length."], [("string", "TITLE", "Soul Field"), ("char", "mark", "F")],
   ['cout << TITLE;', 'cout << " ";', 'cout << mark;', 'cout << " ";', 'cout << TITLE.length();'], hidden=[{"TITLE": "Soul Steal", "mark": "S"}, {"TITLE": "Hit", "mark": "H"}], const=["TITLE"]),
 P("boss_two_doubles", "boss", "Twin Measures", [DBL, VAR, INT, COUT],
   ["Declare the double and the int below.", "Print power, a space, beams.", "Then assign power = 0.5; print a space, then power."], [("double", "power", 2.25), ("int", "beams", 5)],
   ['cout << power;', 'cout << " ";', 'cout << beams;', 'power = 0.5;', 'cout << " ";', 'cout << power;'], hidden=[{"power": 1.75, "beams": 2}, {"power": 10.0, "beams": 0}]),
]

# Wrong answers and edge programs for the gate (the interpreter's verdict must match g++'s on each).
H = ["#include <iostream>", "using namespace std;", "int main() {"]
def prog(*body, head=None): return "\n".join((head if head is not None else H) + ["  " + b for b in body] + ["  return 0;", "}"])
WRONG = [
 prog("int beams = 4.7;", "cout << beams;"),
 prog("int a = 3;"),
 prog('string s = "Forest Ghoul";', "cout << s.length();"),
 prog("double a = 0.1;", "double b = 2.0;", "double c = 1234567.0;", 'cout << a << " " << b << " " << c;'),
 prog("int a = 7;", "int b = 2;", 'cout << a / b << " " << a % b << " " << a * 1.5;'),
 prog("char c = 'K';", "int x = c;", 'cout << x << " " << c + 1 << " " << (c == \'K\');'),
 prog("char c = 'KK';", "cout << c;"),
 prog('char c = "K";', "cout << c;"),
 prog('int x = "5";', "cout << x;"),
 prog("string s = 5;", "cout << s;"),
 prog("const int A = 5;", "A = 6;", "cout << A;"),
 prog("int a = 5", "cout << a;"),
 prog("int beams = 5;", "cout << beam;"),
 prog("int a = 5;", "a = 6;"),
 prog("bool b = true;", "bool f = 3 > 4;", "cout << b << f;"),
 prog('string s = "a" + "b";', "cout << s;"),
 prog('string a = "Blighted";', 'string b = a + " " + "Sprite";', "cout << b << b.length();"),
 prog("std::cout << 5;", head=["#include <iostream>", "int main() {"]),
 prog("cout << 5;", head=["using namespace std;", "int main() {"]),
 prog("double d = -2.50;", 'cout << d << " " << 100.0 << " " << 1e6 << " " << 123456.7;'),
 prog("char c = 'A';", 'string s = "x";', "s = s + c;", "cout << s;"),
 prog("int a = 1;", "int a = 2;", "cout << a;"),
 prog("int a;", "cout << a;"),
 prog('cout << "12 4 K";'),
 prog("int seals = 3;", "cout << seals << endl;"),
 prog("const double DRAIN = 0.04;", "DRAIN = 0.05;", "cout << DRAIN;"),
 prog('string foe = "Ghoul";', "cout << foe.length() << foe;"),
 prog("double x = 1.0 / 3;", "cout << x * 3;"),
 prog("int x = 10;", "double y = x / 4;", "cout << y;"),
 prog("bool open = 5;", "cout << open;"),
 prog("bool on = false;", "on = !on;", "cout << on;"),
 prog("int x = 3;", "bool none = !x;", "cout << none;"),
 prog("bool b = true;", "cout << boolalpha;", "cout << b << (3 > 4);"),
 prog("bool b = false;", "cout << b;", "cout << std::boolalpha << b << \" \" << b;"),
 prog("bool b = true;", "cout << boolalpha << b << endl << !b;"),
]

# The pages-only gate [Sir, 2026-11-30: never require C++ that no page in the game teaches]. A reference solution
# may use only what the Grimoire pages' own code shows (scripts/core/page_library.gd "code"): the first program
# (#include, using namespace std, int main, return 0, the CIN page's intro), one value per cout (COUT:
# `cout << "Revealed";`: no << chaining, no endl), declarations and reassignment (VARIABLE, INT, DOUBLE, CHAR,
# STRING, BOOL, CONST), `!` (BOOL: `barrierOn = !barrierOn;`), `==` (CHAR: `letter == 'K'`), `.length()`
# (STRING), comments. No arithmetic, no `+` or `+=` (no page teaches them). The interpreter may accept more.
NAME = r"[A-Za-z_]\w*"
LIT = r"""(?:-?\d+(?:\.\d+)?|"[^"\\]*"|'[^'\\]'|true|false)"""
VALUE = r"(?:%s|%s\.length\(\)|%s)" % (LIT, NAME, NAME)
EXPR = r"(?:%s|!%s|%s\s*==\s*%s)" % (VALUE, NAME, VALUE, VALUE)
TAUGHT = [re.compile(p) for p in [
    r"#include <(iostream|string)>", r"using namespace std;", r"int main\(\) \{", r"return 0;", r"\}",
    r"(const )?(int|double|char|string|bool) %s = %s;" % (NAME, EXPR),
    r"%s = %s;" % (NAME, EXPR),
    r"cout << %s;" % VALUE,
    r"cout << boolalpha;", # BOOL [Sir, 2026-12-01]: a bool prints as true / false
]]

def untaught(src):
    """The lines of `src` that use C++ no page teaches."""
    out = []
    for line in src.split("\n"):
        code = line.split("//")[0].strip()
        if code and not any(p.fullmatch(code) for p in TAUGHT): out.append(line.strip())
    return out

def compile_run(src, tmp, name):
    path = os.path.join(tmp, name + ".cpp")
    exe = os.path.join(tmp, name + ".exe")
    open(path, "w", encoding="utf-8").write(src)
    r = subprocess.run(["g++", "-std=c++17", "-Wall", "-Werror", path, "-o", exe], capture_output=True, text=True)
    if r.returncode != 0: return False, r.stderr
    run = subprocess.run([exe], capture_output=True, text=True, timeout=10)
    return True, run.stdout

def solution(p, values=None):
    values = values or {}
    lines = ["#include <iostream>", "#include <string>", "using namespace std;", "int main() {"]
    for v in p["vars"]:
        val = values.get(v["name"], v["value"])
        lines.append("  %s%s %s = %s;" % ("const " if v["const"] else "", v["type"], v["name"], lit(v["type"], val)))
    lines += ["  " + b for b in p["body"]] + ["  return 0;", "}"]
    return "\n".join(lines)

def kid_text():
    """The kid-level task text (tools/breakthrough_text.py), loaded by path (python -I adds no script dir)."""
    import importlib.util
    spec = importlib.util.spec_from_file_location("breakthrough_text", os.path.join(os.path.dirname(os.path.abspath(__file__)), "breakthrough_text.py"))
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m.TEXT

def main():
    TEXT = kid_text()
    out_path = sys.argv[1] if len(sys.argv) > 1 else "data/puzzles/breakthrough.json"
    tmp = tempfile.mkdtemp(prefix="breakthrough_")
    bad = 0
    try:
        problems = []
        for p in BANK:
            src = solution(p)
            off = untaught(src)
            if off:
                print("FAIL %s: its solution uses C++ no page teaches: %s" % (p["id"], off)); bad += 1; continue
            ok, res = compile_run(src, tmp, p["id"])
            if not ok:
                print("FAIL %s: the reference solution does not compile:\n%s" % (p["id"], res)); bad += 1; continue
            q = dict(p)
            if p["id"] not in TEXT:
                print("FAIL %s: no kid-level task text in tools/breakthrough_text.py" % p["id"]); bad += 1; continue
            if "cout << boolalpha;" in p["body"] and not any("boolalpha" in t for t in TEXT[p["id"]]["task"]):
                print("FAIL %s: it prints a bool, but its task never says cout << boolalpha;" % p["id"]); bad += 1; continue
            q["task"] = TEXT[p["id"]]["task"]
            q["remember"] = TEXT[p["id"]]["remember"]
            q["warn"] = TEXT[p["id"]]["warn"]
            q["solution"] = src
            q["expected"] = res
            q["hidden_expected"] = []
            for k, h in enumerate(p["hidden"]):
                hs = solution(p, h)
                ok2, res2 = compile_run(hs, tmp, "%s_h%d" % (p["id"], k))
                if not ok2: print("FAIL %s hidden %d:\n%s" % (p["id"], k, res2)); bad += 1; continue
                if res2 == res: print("FAIL %s hidden %d prints the same as the shown values: it can't catch hardcoding" % (p["id"], k)); bad += 1
                q["hidden_expected"].append(res2)
            problems.append(q)
        wrong = []
        for k, src in enumerate(WRONG):
            ok, res = compile_run(src, tmp, "wrong%d" % k)
            wrong.append({"source": src, "gpp_ok": ok, "gpp_output": res if ok else ""})
        bands = {}
        for p in problems: bands[p["band"]] = bands.get(p["band"], 0) + 1
        bank = {"_doc": "Breakthrough Chanting's bank [docs/plan-breakthrough-chanting.md §8], generated by tools/make_breakthrough_bank.py: "
                "each problem's solution, expected and hidden_expected outputs come from g++ -std=c++17 -Wall -Werror; `wrong` holds g++'s "
                "verdicts on wrong and edge programs. test_breakthrough.gd fails if the interpreter disagrees with any of it.",
                "gpp": subprocess.run(["g++", "--version"], capture_output=True, text=True).stdout.splitlines()[0],
                "problems": problems, "wrong": wrong}
        with open(out_path, "w", encoding="utf-8", newline="\n") as f: json.dump(bank, f, indent="\t", ensure_ascii=False)
        print("%d problems (%s), %d wrong-answer programs (%d compile)" % (len(problems), ", ".join("%s: %d" % kv for kv in sorted(bands.items())), len(wrong), sum(1 for w in wrong if w["gpp_ok"])))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    sys.exit(1 if bad else 0)

if __name__ == "__main__":
    main()
