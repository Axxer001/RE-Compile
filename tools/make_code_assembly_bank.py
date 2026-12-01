import json, os, subprocess, sys, tempfile, shutil
# Code Assembly banks [Sir R2; C++ since 2026-11-14]: per page, 8 variants. Since
# S-05 [Sir, 2026-11-28] the pages are the E-rank spells: the five unlocked by Code
# Assembly each teach their own concept, and CIN's bank (the C++ Intro program) feeds
# the chant's first tier:
#   scorch_and_burn            Intro      first program: #include, main, return 0
#   variable_medical_reserve   Variables  a named box: declare, read, change
#   double_initialized_strike  double     numbers with decimals
#   char_rune_amplification    char       one character in single quotes, ==
#   string_curse_of_ra         string     text, + to join, .length()
#   const_life_drain           const      read-only values (and comments)
# A page's code uses only what its lesson and the earlier ones teach. All text
# is original. Each variant: lines in the correct order; "swap": groups of line
# indices that may come in any order among themselves. Variant 0 is shown on
# the unlocked page. Every variant is compiled with `g++ -fsyntax-only`, then built and run: its `output` (and the
# `input` typed into one that reads it) is what the assembled program shows before its page unlocks.
#   python tools/make_code_assembly_bank.py data/puzzles/code_assembly.json
def V(*lines, swap=None, inp=None):
    v = {"lines": list(lines), "swap": swap or []}
    if inp is not None: v["_input"] = inp  # what is typed into this variant when it is run (cin); default INPUT
    return v
INC = "#include <iostream>"
USE = "using namespace std;"
MAIN = "int main() {"
RET = "  return 0;"
END = "}"
STR = "#include <string>"
MATH = "#include <cmath>"
def prog(*body, swap=None, use=True, head=None, inp=None):
    top = [INC] + ([USE] if use else []) if head is None else list(head)
    return V(*top, MAIN, *body, RET, END, swap=swap, inp=inp)

BANK = {
 # The E-rank spells' Code Assembly pages [S-05, Sir 2026-11-28]: each teaches its own concept.
 "variable_medical_reserve": {"topic": "C++ Variables: a named box that holds one value; it can be read and changed", "variants": [
  prog('  int reserve = 5;', '  reserve = 10;', '  cout << "Reserve: " << reserve << endl;'),
  prog('  int ticks = 20;', '  double power = 0.02;', '  cout << "Ticks: " << ticks << endl;', '  cout << "Power per tick: " << power << endl;', swap=[[3, 4]]),
  prog('  int length = 20;', '  int width = 5;', '  cout << length << " m long, " << width << " m wide" << endl;', swap=[[3, 4]]),
  prog('  int mp = 50;', '  mp = mp - 50;', '  cout << "MP left: " << mp << endl;'),
  prog('  double tick = 0.5;', '  int count = 10;', '  cout << tick * count << " seconds of fire" << endl;', swap=[[3, 4]]),
  prog('  int hits = 0;', '  hits = hits + 1;', '  hits = hits + 1;', '  cout << "Hits: " << hits << endl;'),
  prog('  int kills = 3;', '  int stored = kills * 5;', '  cout << stored << "% stored" << endl;'),
  prog('  int hp = 90;', '  hp = hp + 10;', '  cout << "HP: " << hp << endl;'),
 ]},
 "double_initialized_strike": {"topic": "C++ double: numbers with decimals, unlike int", "variants": [
  prog('  double power = 1.25;', '  cout << "Power: " << power << endl;'),
  prog('  double level = 1.00;', '  level = level + 0.25;', '  cout << "Multiplier: " << level << endl;'),
  prog('  double width = 2.5;', '  double length = 40.0;', '  cout << length << " m by " << width << " m" << endl;', swap=[[3, 4]]),
  prog('  int whole = 7;', '  double precise = 7.25;', '  cout << whole << " and " << precise << endl;', swap=[[3, 4]]),
  prog('  double damage = 2.5;', '  double mult = 2.0;', '  cout << damage * mult << endl;', swap=[[3, 4]]),
  prog('  double seconds = 1.5;', '  cout << "Wind-up: " << seconds << " s" << endl;'),
  prog('  double half = 10.0 / 4;', '  cout << half << endl;'),
  prog('  double mp = 50.0;', '  mp = mp + 10.0;', '  cout << "MP: " << mp << endl;'),
 ]},
 "char_rune_amplification": {"topic": "C++ char: exactly one character, in single quotes, compared with ==", "variants": [
  prog("  char letter = 'K';", '  cout << "Rune " << letter << endl;'),
  prog("  char grade = 'E';", '  cout << "Rank " << grade << endl;'),
  prog("  char first = 'B';", "  bool match = first == 'B';", '  cout << boolalpha;', '  cout << match << endl;'),
  prog("  char rune = 'A';", "  rune = 'Z';", '  cout << rune << endl;'),
  prog("  char a = 'F';", "  char b = 'K';", '  cout << a << b << endl;', swap=[[3, 4]]),
  prog("  char mark = '!';", '  cout << "Amplify" << mark << endl;'),
  prog("  char letter = 'K';", "  if (letter == 'K') {", '    cout << "Kostas Mortus" << endl;', '  }'),
  prog("  char initial = 'S';", '  cout << "Sprite starts with " << initial << endl;'),
 ]},
 "string_curse_of_ra": {"topic": "C++ string: text in double quotes, characters in order, and .length()", "variants": [
  prog('  string name = "Forest Ghoul";', '  cout << name.length() << endl;', head=[INC, STR, USE], swap=[[0, 1]]),
  prog('  string first = "Blighted";', '  string second = "Sprite";', '  string both = first + " " + second;', '  cout << both << endl;', head=[INC, STR, USE], swap=[[0, 1], [4, 5]]),
  prog('  string curse = "Curse of Ra";', '  cout << curse << endl;', head=[INC, STR, USE], swap=[[0, 1]]),
  prog('  string word = "Ghoul";', '  cout << word << " has " << word.length() << " letters" << endl;', head=[INC, STR, USE], swap=[[0, 1]]),
  prog('  string name;', '  cout << "Name an enemy: ";', '  cin >> name;', '  cout << "Cursed: " + name << endl;', head=[INC, STR, USE], swap=[[0, 1]]),
  prog('  string call = "Kostas";', '  call += " Mortus";', '  cout << call << endl;', head=[INC, STR, USE], swap=[[0, 1]]),
  prog('  string a = "Ghoul";', '  string b = "Ghuol";', '  cout << boolalpha;', '  cout << (a == b) << endl;', head=[INC, STR, USE], swap=[[0, 1], [4, 5]]),
  prog('  string empty = "";', '  cout << "Length: " << empty.length() << endl;', head=[INC, STR, USE], swap=[[0, 1]]),
 ]},
 "const_life_drain": {"topic": "C++ const: a read-only variable that can never change", "variants": [
  prog('  const double DRAIN = 0.04; // 4% per second', '  cout << "Drain: " << DRAIN << endl;'),
  prog('  const int SECONDS = 5;', '  // SECONDS = 6; would not compile', '  cout << SECONDS << " seconds" << endl;'),
  prog('  const double HEAL = 0.5; // half comes back', '  double dealt = 400.0;', '  cout << dealt * HEAL << endl;', swap=[[3, 4]]),
  prog('  /* the latch reaches 12 m */', '  const int RANGE = 12;', '  cout << "Range: " << RANGE << " m" << endl;'),
  prog('  const double BURN = 5.0;', '  cout << "Burn: " << BURN << " s" << endl;'),
  prog('  const int MAX_BEAMS = 5; // read-only', '  cout << MAX_BEAMS << endl;'),
  prog('  const double SLOW = 0.8;', '  /* never changes */', '  cout << SLOW << endl;'),
  prog('  const int CAP = 40; // percent', '  int amount = 26;', '  cout << amount << " of " << CAP << endl;', swap=[[3, 4]]),
 ]},
 # The tutorial's pages [Sir, 2026-12-01; plan-tutorial §3]: a new save owns COUT and CIN sealed and finds MAIN on the
 # path; INT and BOOL are found on the map. MAIN only needs main() itself (the Grimoire explains #include and
 # return 0 before it); COUT adds cout; INT and BOOL add their own type. Unlock order: MAIN, COUT, CIN.
 "main_function": {"topic": "C++ main: every program starts running inside main()", "variants": [
  V(INC, MAIN, RET, END),
  V(INC, USE, MAIN, RET, END),
  V(MAIN, RET, END),
  V(INC, MAIN, RET, END),
  V(INC, USE, MAIN, RET, END),
  V(MAIN, RET, END),
  V(INC, MAIN, RET, END),
  V(INC, USE, MAIN, RET, END),
 ]},
 "cout_revelation": {"topic": "C++ cout: show text on the screen with cout <<", "variants": [
  prog('  cout << "Revealed!";'),
  prog('  cout << "I see you, Sprite.";'),
  prog('  cout << "Nothing hides from the light.";'),
  prog('  cout << "Weak spot found!";'),
  prog('  cout << "Revealed: ";', '  cout << "Blighted Sprite";'),
  prog('  cout << "Look closer...";'),
  prog('  cout << "Hidden things, show yourselves!";'),
  prog('  cout << "The truth comes out.";'),
 ]},
 "int_initialized_blast": {"topic": "C++ int: a whole number in a named box", "variants": [
  prog('  int power = 7;', '  cout << power;'),
  prog('  int blast = 150;', '  cout << "Blast: " << blast;'),
  prog('  int charges = 3;', '  cout << charges << " charges";'),
  prog('  int damage = 60;', '  cout << damage << " damage!";'),
  prog('  int sprites = 3;', '  cout << "Sprites: " << sprites;'),
  prog('  int level = 2;', '  cout << "Level " << level;'),
  prog('  int mp = 60;', '  cout << mp << " MP";'),
  prog('  int seconds = 10;', '  cout << seconds << " s to recharge";'),
 ]},
 # [Sir, 2026-12-01] a bool shown on screen reads true / false: cout << boolalpha; first, as C++ prints it.
 "bool_barrier": {"topic": "C++ bool: true or false (cout << boolalpha; shows the words)", "variants": [
  prog('  bool shield = true;', '  cout << boolalpha;', '  cout << shield;'),
  prog('  bool raised = false;', '  cout << boolalpha;', '  cout << raised;'),
  prog('  bool safe = true;', '  cout << boolalpha;', '  cout << "Safe: " << safe;'),
  prog('  bool broken = false;', '  cout << boolalpha;', '  cout << "Broken: " << broken;'),
  prog('  bool up = true;', '  cout << boolalpha;', '  cout << "Barrier up: " << up;'),
  prog('  bool hit = false;', '  cout << boolalpha;', '  cout << hit;'),
  prog('  bool ready = true;', '  cout << boolalpha;', '  cout << "Ready: " << ready;'),
  prog('  bool open = false;', '  cout << boolalpha;', '  cout << "Open: " << open;'),
 ]},
 # CIN [Sir, 2026-12-01]: its Code Assembly teaches cin, reading a value typed in into a declared box (and showing it
 # back with cout). Each variant says what is typed into it when it runs.
 "scorch_and_burn": {"topic": "C++ cin: cin >> takes a value typed in and puts it in a box", "variants": [
  prog('  int power;', '  cin >> power;', '  cout << power;', inp="7"),
  prog('  int sprites;', '  cin >> sprites;', '  cout << sprites << " sprites!";', inp="3"),
  prog('  int heat;', '  cout << "How hot? ";', '  cin >> heat;', '  cout << heat;', inp="9"),
  prog('  int mp;', '  cin >> mp;', '  cout << "MP: " << mp;', inp="50"),
  prog('  int burn;', '  cin >> burn;', '  cout << "Burn for " << burn << " s";', inp="5"),
  prog('  int charge;', '  cin >> charge;', '  cout << "Charged: " << charge;', inp="4"),
  prog('  int level;', '  cout << "Level? ";', '  cin >> level;', '  cout << "Level " << level;', inp="2"),
  prog('  int hits;', '  cin >> hits;', '  cout << hits << " hits";', inp="6"),
 ]},
 # The C++ Intro (#include, main, return 0): CIN's bank until 2026-12-01, now the stat chant's tier-1 source only
 # (chant_engine.SOURCE_BANK), not a page's Code Assembly.
 "first_program": {"topic": "C++ Intro: your first program (#include, main, return 0)", "variants": [
  prog('  cout << "Scorch and Burn: the fireball flies!";'),
  prog('  cout << "A spark leaves your hand.";'),
  prog('  cout << "Flames answer the call.";'),
  prog('  cout << "The first page of the grimoire is open.";'),
  prog('  cout << "Burn marks the ground where it lands.";'),
  prog('  cout << "Fireball ready.";'),
  prog('  cout << "Heat gathers in your palm.";'),
  prog('  cout << "The scorch spreads three and a half metres.";'),
 ]},
}

def gpp():
    for name in ("g++", "g++.exe"):
        p = shutil.which(name)
        if p: return p
    return None

INPUT = "Ghoul" + chr(10)   # typed into a variant that reads input (cin), when it is run
import re
DECL = re.compile(r"^(?:const\s+)?(int|double|char|string|bool)\s+([A-Za-z_]\w*)")
SET = re.compile(r"^([A-Za-z_]\w*)\s*=[^=]")
CIN = re.compile(r"cin\s*>>\s*([A-Za-z_]\w*)")

MARK = "@@READ@@"

def terminal(compiler, lines, typed):
    """[Sir, 2026-12-01] What a real terminal shows for a program that reads input: the program's own output, with each
    line the player types echoed where cin reads it, then the Enter's new line. A marker printed right after every cin
    line finds the reads; each is replaced with the next typed line and a newline."""
    body = []
    for l in lines:
        body.append(l)
        if "cin >>" in l:
            ind = l[:len(l) - len(l.lstrip())]
            body.append(ind + 'cout << "%s";' % MARK)
    with tempfile.NamedTemporaryFile("w", suffix=".cpp", delete=False, encoding="utf-8") as f:
        f.write("\n".join(body) + "\n")
        src = f.name
    exe = src[:-4] + ".exe"
    r = subprocess.run([compiler, "-std=c++17", "-w", src, "-o", exe], capture_output=True, text=True)
    os.unlink(src)
    assert r.returncode == 0, (lines, r.stderr[:300])
    run = subprocess.run([exe], input=typed, capture_output=True, text=True, timeout=10)
    os.unlink(exe)
    parts = run.stdout.split(MARK)
    said = typed.split(chr(10))
    out = parts[0]
    for k in range(1, len(parts)):
        out += (said[k - 1] if k - 1 < len(said) else "") + chr(10) + parts[k]
    return out

def results(compiler, lines, typed=None):
    """[2026-11-30] What each line does when it runs, for the Spell Chant's "see it work" step: a cout line's own
    output (the other couts taken out), or the value a box holds right after a line that makes, changes or fills it
    (a probe cout put in after it). Built and run with g++; a line that doesn't run (inside a false if) gets none."""
    types = {}
    for l in lines:
        m = DECL.search(l.strip())
        if m: types[m.group(2)] = m.group(1)
    reads = any("cin" in l for l in lines)
    out = {}
    for li, l in enumerate(lines):
        t = l.strip()
        name = None
        m = DECL.search(t) or SET.search(t) or CIN.search(t)
        if t.startswith("int main"): continue
        if t.startswith("cout"): kind = "prints"
        elif m: kind, name = "holds", m.group(m.lastindex)
        else: continue
        # [2026-12-01] a box made with no value (int power;) holds nothing yet worth showing: an int's is garbage
        # until cin fills it. A string made empty is "" (shown as "nothing yet").
        if kind == "holds" and DECL.search(t) and "=" not in t and "cin" not in t and types.get(name) != "string": continue
        body = []
        for k, x in enumerate(lines):
            if k != li and x.strip().startswith("cout") and x.strip() != "cout << boolalpha;": continue # (boolalpha stays: it prints nothing, it sets how bools print)
            body.append(x)
            if k == li and name:
                ind = x[:len(x) - len(x.lstrip())]
                body.append(ind + ("cout << (%s ? \"true\" : \"false\");" % name if types.get(name) == "bool" else "cout << %s;" % name))
        with tempfile.NamedTemporaryFile("w", suffix=".cpp", delete=False, encoding="utf-8") as f:
            f.write("\n".join(body) + "\n")
            src = f.name
        exe = src[:-4] + ".exe"
        r = subprocess.run([compiler, "-std=c++17", "-w", src, "-o", exe], capture_output=True, text=True)
        os.unlink(src)
        assert r.returncode == 0, (lines, li, r.stderr[:300])
        run = subprocess.run([exe], input=(typed or INPUT) if reads else "", capture_output=True, text=True, timeout=10)
        os.unlink(exe)
        text = run.stdout
        if kind == "prints":
            if text != "": out[str(li)] = {"prints": text}
        elif text != "" or types.get(name) == "string":
            out[str(li)] = {"box": name, "type": types.get(name, ""), "value": text}
    return out

bad = 0
compiler = gpp()
if compiler is None:
    print("g++ not found: cannot check the bank"); sys.exit(2)
for pid, b in BANK.items():
    assert len(b["variants"]) >= 8, pid
    for i, v in enumerate(b["variants"]):
        for g in v["swap"]:
            assert all(0 <= k < len(v["lines"]) for k in g), (pid, i)
        with tempfile.NamedTemporaryFile("w", suffix=".cpp", delete=False, encoding="utf-8") as f:
            f.write("\n".join(v["lines"]) + "\n")
            path = f.name
        r = subprocess.run([compiler, "-std=c++17", "-fsyntax-only", "-Wall", "-Werror", path], capture_output=True, text=True)
        if r.returncode != 0:
            bad += 1; print("G++", pid, i, r.stderr.strip()[:300])
        else:
            # [2026-11-30] the assembled program is "run" before its page unlocks: record what it prints (a program that
            # reads input gets INPUT typed in, kept beside it).
            exe = path[:-4] + ".exe"
            b2 = subprocess.run([compiler, "-std=c++17", "-Wall", "-Werror", path, "-o", exe], capture_output=True, text=True)
            if b2.returncode != 0:
                bad += 1; print("G++ build", pid, i, b2.stderr.strip()[:300])
            else:
                reads = any("cin" in l for l in v["lines"])
                typed = (v.pop("_input") + chr(10)) if "_input" in v else INPUT
                run = subprocess.run([exe], input=typed if reads else "", capture_output=True, text=True, timeout=10)
                v["output"] = run.stdout
                if reads:
                    v["input"] = typed.strip()
                    v["terminal"] = terminal(compiler, v["lines"], typed) # what the screen shows, typing echoed
                os.unlink(exe)
                v["results"] = results(compiler, v["lines"], typed)
        os.unlink(path)
if bad:
    print("compile errors:", bad); sys.exit(1)
# [Sir, 2026-12-01] one fixed puzzle per page: a page's Code Assembly is its first variant, always the same problem.
# The stat chant still cuts its blanks from the whole sets: those pages keep them as chant-only sources
# ("chant:<page>", read through chant_engine.SOURCE_BANK); first_program is the chant's own already.
CHANT_PAGES = ["variable_medical_reserve", "double_initialized_strike", "char_rune_amplification", "string_curse_of_ra", "const_life_drain"]
OUT = {}
for pid, b in BANK.items():
    if pid == "first_program":
        OUT[pid] = b
        continue
    if pid in CHANT_PAGES: OUT["chant:" + pid] = {"topic": b["topic"], "variants": b["variants"]}
    OUT[pid] = {"topic": b["topic"], "variants": b["variants"][:1]}
out = sys.argv[1]
json.dump(OUT, open(out, "w", encoding="utf-8", newline="\n"), indent=1, ensure_ascii=False)
print("ok", {k: len(v["variants"]) for k, v in OUT.items()}, "compiled with", compiler)
