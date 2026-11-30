extends RefCounted
## Breakthrough Chanting's C++ interpreter [Sir, 2026-11-30; docs/plan-breakthrough-chanting.md §5]: exactly the
## C++ the Grimoire's pages teach, growing as pages are added. Not a compiler: Mobile can't run one, and its
## errors are unreadable for beginners. Pure and headless.
##
## Supported (each from a page's lesson or its Code Assembly code):
##   #include <iostream> / <string>; using namespace std; int main() { ... return 0; }     (CIN intro, MAIN)
##   cout << a << b << endl;  std:: prefixes                                              (COUT)
##   cout << boolalpha;  (bools print as true / false from then on, as C++ does)           (BOOL)
##   [const] int / double / char / string / bool  name [= expr] [, name2 [= expr]] ;     (INT, DOUBLE, CHAR,
##   name = expr;  += -= *= /=                                                             STRING, BOOL, VARIABLE,
##   + - * / % ( ), == != < > <= >=, !, s.length() / s.size(), true / false, // and /* */  CONST)
## The same verdicts as g++ -std=c++17 -Wall -Werror on that subset (the bank's gate checks it): an unused or
## set-but-unused variable, reading one that has no value, 'KK', "a" + "b", string s = 5, char c = "K", a const
## changed, a name declared twice, a missing ; or #include <iostream> are all errors. int x = 4.7 is legal (4).
## Doubles print as cout does by default (6 significant digits, %g).
##
## run(source, overrides) -> {ok, output, error: {line, message}, decls: [{name, type, const, raw, line}]}
## `overrides` {name: value} replaces a declaration's initial value (the hidden checks).

const TYPES := ["int", "double", "char", "string", "bool"]
const NOT_YET := {"if": "if", "else": "else", "while": "while", "for": "for", "do": "do", "switch": "switch",
	"cin": "cin >> (reading input)", "float": "float", "long": "long", "auto": "auto", "unsigned": "unsigned"}

var toks: Array = []      # {k: id|num|str|chr|op|pp, v, line}
var i := 0
var vars := {}            # name -> {type, value, const, init, line, reads}
var out := ""
var decls: Array = []
var overrides := {}
var has_iostream := false
var boolalpha := false    # [Sir, 2026-12-01] cout << boolalpha: a bool prints as true / false, not 1 / 0
var has_using := false
var err := {}

static func run(source: String, overrides_in := {}) -> Dictionary:
	var it = load("res://scripts/core/cpp_interpreter.gd").new()
	return it._run(source, overrides_in)

func _run(source: String, overrides_in: Dictionary) -> Dictionary:
	overrides = overrides_in
	var lex := _lex(source)
	if not lex.is_empty(): return _fail(lex)
	_program()
	if err.is_empty(): _unused()
	if not err.is_empty(): return _fail(err)
	return {"ok": true, "output": out, "error": {}, "decls": decls}

func _fail(e: Dictionary) -> Dictionary:
	return {"ok": false, "output": "", "error": e, "decls": decls}

func _error(line: int, message: String) -> void:
	if err.is_empty(): err = {"line": line, "message": message}

# ---- the lexer ---------------------------------------------------------------------------------

func _lex(src: String) -> Dictionary:
	var line := 1
	var n := src.length()
	var p := 0
	var line_start := true
	while p < n:
		var ch := src[p]
		if ch == "\n":
			line += 1
			p += 1
			line_start = true
			continue
		if ch == " " or ch == "\t" or ch == "\r":
			p += 1
			continue
		if ch == "/" and p + 1 < n and src[p + 1] == "/":
			while p < n and src[p] != "\n": p += 1
			continue
		if ch == "/" and p + 1 < n and src[p + 1] == "*":
			var start_line := line
			p += 2
			while p < n and not (src[p] == "*" and p + 1 < n and src[p + 1] == "/"):
				if src[p] == "\n": line += 1
				p += 1
			if p >= n: return {"line": start_line, "message": "This /* comment is never closed with */."}
			p += 2
			continue
		if ch == "#" and line_start:
			var e := p
			while e < n and src[e] != "\n": e += 1
			toks.append({"k": "pp", "v": src.substr(p, e - p).strip_edges(), "line": line})
			p = e
			continue
		line_start = false
		if _is_alpha(ch):
			var e := p
			while e < n and (_is_alpha(src[e]) or _is_digit(src[e])): e += 1
			toks.append({"k": "id", "v": src.substr(p, e - p), "line": line})
			p = e
			continue
		if _is_digit(ch) or (ch == "." and p + 1 < n and _is_digit(src[p + 1])):
			var e := p
			var is_float := false
			while e < n and (_is_digit(src[e]) or src[e] == "."):
				if src[e] == ".": is_float = true
				e += 1
			if e < n and (src[e] == "e" or src[e] == "E"):
				is_float = true
				e += 1
				if e < n and (src[e] == "+" or src[e] == "-"): e += 1
				while e < n and _is_digit(src[e]): e += 1
			var txt := src.substr(p, e - p)
			toks.append({"k": "num", "v": txt.to_float() if is_float else float(txt.to_int()), "float": is_float, "line": line})
			p = e
			continue
		if ch == "\"" or ch == "'":
			var q := ch
			var e := p + 1
			var s := ""
			while e < n and src[e] != q:
				if src[e] == "\n": return {"line": line, "message": "This %s is never closed: end it with %s on the same line." % ["text" if q == "\"" else "character", q]}
				if src[e] == "\\" and e + 1 < n:
					var esc := src[e + 1]
					s += {"n": "\n", "t": "\t", "\\": "\\", "\"": "\"", "'": "'"}.get(esc, esc)
					e += 2
					continue
				s += src[e]
				e += 1
			if e >= n: return {"line": line, "message": "This %s is never closed with %s." % ["text" if q == "\"" else "character", q]}
			if q == "'":
				if s.length() == 0: return {"line": line, "message": "'' is empty: a char holds exactly one character, like 'K'."}
				if s.length() > 1: return {"line": line, "message": "'%s' has %d characters: a char holds exactly one, like 'K'. For text, use \"double quotes\" and a string." % [s, s.length()]}
				toks.append({"k": "chr", "v": s, "line": line})
			else:
				toks.append({"k": "str", "v": s, "line": line})
			p = e + 1
			continue
		var two := src.substr(p, 2)
		if two in ["<<", ">>", "==", "!=", "<=", ">=", "::", "+=", "-=", "*=", "/=", "++", "--", "&&", "||"]:
			toks.append({"k": "op", "v": two, "line": line})
			p += 2
			continue
		if ch in ["+", "-", "*", "/", "%", "=", "(", ")", "{", "}", ";", "<", ">", ".", ",", "!", "[", "]", "&", "|"]:
			toks.append({"k": "op", "v": ch, "line": line})
			p += 1
			continue
		return {"line": line, "message": "'%s' isn't part of the C++ your pages teach." % ch}
	return {}

static func _is_alpha(c: String) -> bool:
	return (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or c == "_"

static func _is_digit(c: String) -> bool:
	return c >= "0" and c <= "9"

# ---- the token stream ----------------------------------------------------------------------------

func _peek(o := 0) -> Dictionary:
	return toks[i + o] if i + o < toks.size() else {"k": "eof", "v": "", "line": _last_line()}

func _last_line() -> int:
	return int(toks.back().line) if not toks.is_empty() else 1

func _is(v: String, o := 0) -> bool:
	var t := _peek(o)
	return t.k in ["op", "id"] and String(t.v) == v

func _take() -> Dictionary:
	var t := _peek()
	i += 1
	return t

func _expect(v: String, what: String) -> bool:
	if _is(v):
		i += 1
		return true
	var t := _peek()
	var line: int = int(t.line)
	if v == ";": # the statement before ends on the previous token's line
		line = int(toks[i - 1].line) if i > 0 else line
		_error(line, "This line needs a ; at the end. Every C++ instruction ends with one.")
	else:
		_error(line, "Expected %s here%s." % [what, "" if t.k == "eof" else ", not '%s'" % str(t.v)])
	return false

# ---- the program ----------------------------------------------------------------------------------

func _program() -> void:
	var has_main := false
	while _peek().k != "eof" and err.is_empty():
		var t := _peek()
		if t.k == "pp":
			_include(t)
			i += 1
		elif _is("using"):
			i += 1
			if not (_is("namespace") and _is("std", 1)):
				_error(int(t.line), "Write it as: using namespace std;")
				return
			i += 2
			if not _expect(";", ";"): return
			has_using = true
		elif _is("int") and _is("main", 1):
			if has_main:
				_error(int(t.line), "There can be only one main().")
				return
			has_main = true
			i += 2
			if not _expect("(", "( after main"): return
			if not _expect(")", ")"): return
			if not _expect("{", "{ to open main's body"): return
			_body()
		else:
			_error(int(t.line), "Outside main(), only #include, using namespace std; and int main() { ... } belong here.")
			return
	if err.is_empty() and not has_main: _error(_last_line(), "Every program needs int main() { ... }. That's where the computer starts reading.")

func _include(t: Dictionary) -> void:
	var s: String = String(t.v).replace(" ", "")
	if s == "#include<iostream>": has_iostream = true
	elif s == "#include<string>": pass
	else: _error(int(t.line), "Only #include <iostream> and #include <string> are on your pages.")

## main's body, up to its closing }. A return ends the run (later lines are still checked by g++, so read on).
func _body() -> void:
	var returned := false
	while err.is_empty():
		var t := _peek()
		if t.k == "eof":
			_error(_last_line(), "main() needs a closing } at the end.")
			return
		if _is("}"):
			i += 1
			return
		if _is(";"):
			i += 1
			continue
		if _is("return"):
			i += 1
			if not _is(";"):
				var v := _expr()
				if not err.is_empty(): return
				if v.t == "string" or v.t == "strlit": _error(int(t.line), "main() returns a number: return 0;")
			if not _expect(";", ";"): return
			returned = true
			continue
		_statement(returned)

func _statement(dead: bool) -> void:
	var t := _peek()
	var line: int = int(t.line)
	if t.k == "id" and NOT_YET.has(String(t.v)):
		_error(line, "%s isn't on any of your Grimoire pages yet, so the seal won't take it." % NOT_YET[String(t.v)])
		return
	var is_const := false
	if _is("const"):
		is_const = true
		i += 1
	if _is("std") and _is("::", 1) and _peek(2).k == "id" and String(_peek(2).v) in ["string", "cout", "endl", "boolalpha"]: i += 2
	var tt := _peek()
	if tt.k == "id" and String(tt.v) in TYPES:
		i += 1
		_declaration(String(tt.v), is_const, line, dead)
		return
	if is_const:
		_error(line, "const goes before a type: const int NAME = 5;")
		return
	if tt.k == "id" and String(tt.v) == "cout":
		if not has_iostream:
			_error(line, "cout needs #include <iostream> at the top of the program.")
			return
		if not has_using and not (i >= 2 and _is("::", -1)):
			_error(line, "cout lives in std: write std::cout, or add using namespace std; at the top.")
			return
		i += 1
		_cout(dead)
		return
	if tt.k == "id" and (_is("=", 1) or _is("+=", 1) or _is("-=", 1) or _is("*=", 1) or _is("/=", 1)):
		_assign(dead)
		return
	if tt.k == "id" and (_is("++", 1) or _is("--", 1)) or _is("++") or _is("--"):
		_error(line, "++ and -- aren't on your pages yet: write x = x + 1; instead.")
		return
	if tt.k == "id" and not vars.has(String(tt.v)) and not String(tt.v) in ["std", "endl", "boolalpha"]:
		_error(line, _unknown(String(tt.v)))
		return
	_error(line, "The seal can't read this line. Inside main, a line makes a box, changes a box, or prints with cout.")

func _declaration(type: String, is_const: bool, line: int, dead: bool) -> void:
	if type == "string" and not has_using and not (i >= 2 and _is("::", -2)):
		_error(line, "string lives in std: write std::string, or add using namespace std; at the top.")
		return
	while err.is_empty():
		var nt := _take()
		if nt.k != "id" or String(nt.v) in TYPES or String(nt.v) in ["const", "return", "cout", "main"]:
			_error(int(nt.line), "After the type comes the variable's name, like: %s score = ...;" % type)
			return
		var name := String(nt.v)
		if vars.has(name):
			_error(int(nt.line), "You already made a box called '%s' (line %d). Make a box once; after that, change it with = and no type." % [name, int(vars[name].line)])
			return
		var v := {"type": type, "value": null, "const": is_const, "line": int(nt.line), "reads": 0, "set": false}
		var raw: Variant = null
		if _is("="):
			i += 1
			var e := _expr()
			if not err.is_empty(): return
			raw = e
			if overrides.has(name): e = typed_literal(overrides[name], type)
			v.value = _convert(e, type, int(nt.line), true, name)
			if not err.is_empty(): return
		elif is_const:
			_error(int(nt.line), "A const needs its value where it's declared: const %s %s = ...;" % [type, name])
			return
		vars[name] = v
		decls.append({"name": name, "type": type, "const": is_const, "raw": raw, "line": int(nt.line)})
		if _is(","):
			i += 1
			continue
		_expect(";", ";")
		return

func _assign(dead: bool) -> void:
	var nt := _take()
	var name := String(nt.v)
	var op := String(_take().v)
	if not vars.has(name):
		_error(int(nt.line), _unknown(name))
		return
	var v: Dictionary = vars[name]
	if v.const:
		_error(int(nt.line), "%s is const, so it can never change. Leave it as it was made." % name)
		return
	var e := _expr()
	if not err.is_empty(): return
	if op != "=":
		if v.value == null:
			_error(int(nt.line), "'%s' has no value yet, so %s can't add to it." % [name, op])
			return
		e = _binary(op.left(1), {"t": v.type, "v": v.value}, e, int(nt.line)) # (not a read: g++ still calls it set but unused)
		if not err.is_empty(): return
	v.value = _convert(e, v.type, int(nt.line), false, name)
	v.set = true
	_expect(";", ";")

func _cout(dead: bool) -> void:
	var line: int = int(_peek(-1).line)
	var printed := ""
	var ba := boolalpha
	if not _is("<<"):
		_error(line, "cout prints with <<: cout << value;")
		return
	while _is("<<"):
		i += 1
		if _is("endl") or (_is("std") and _is("::", 1) and _is("endl", 2)):
			if _is("std"): i += 2
			i += 1
			printed += "\n"
			continue
		if _is("boolalpha") or (_is("std") and _is("::", 1) and _is("boolalpha", 2)):
			if _is("std"): i += 2
			i += 1
			ba = true # prints nothing itself: every bool after it shows as a word
			continue
		var e := _additive()
		if not err.is_empty(): return
		printed += _text(e, ba)
	if _is("==") or _is("!=") or _is("<") or _is(">") or _is("<=") or _is(">="):
		_error(line, "To print a comparison, put it in brackets: cout << (a == b);")
		return
	if not _expect(";", ";"): return
	if not dead:
		out += printed
		boolalpha = ba

# ---- expressions -------------------------------------------------------------------------------------
# A value: {t: int|double|char|bool|string|strlit, v}

func _expr() -> Dictionary:
	var a := _relational()
	while err.is_empty() and (_is("==") or _is("!=")):
		var op := String(_take().v)
		var b := _relational()
		if not err.is_empty(): return {}
		a = _compare(op, a, b, int(_peek(-1).line))
	return a

func _relational() -> Dictionary:
	var a := _additive()
	while err.is_empty() and (_is("<") or _is(">") or _is("<=") or _is(">=")):
		var op := String(_take().v)
		var b := _additive()
		if not err.is_empty(): return {}
		a = _compare(op, a, b, int(_peek(-1).line))
	return a

func _additive() -> Dictionary:
	var a := _term()
	while err.is_empty() and (_is("+") or _is("-")):
		var op := String(_take().v)
		var b := _term()
		if not err.is_empty(): return {}
		a = _binary(op, a, b, int(_peek(-1).line))
	return a

func _term() -> Dictionary:
	var a := _unary()
	while err.is_empty() and (_is("*") or _is("/") or _is("%")):
		var op := String(_take().v)
		var b := _unary()
		if not err.is_empty(): return {}
		a = _binary(op, a, b, int(_peek(-1).line))
	return a

func _unary() -> Dictionary:
	if _is("-"):
		var line: int = int(_take().line)
		var a := _unary()
		if not err.is_empty(): return {}
		if not _numeric(a.t):
			_error(line, "- only goes in front of a number.")
			return {}
		return {"t": "double" if a.t == "double" else "int", "v": -_num(a)}
	if _is("+"):
		i += 1
		return _unary()
	if _is("!"): # BOOL: barrierOn = !barrierOn;
		var nline: int = int(_take().line)
		var a := _unary()
		if not err.is_empty(): return {}
		if not _numeric(a.t):
			_error(nline, "! flips a bool (or a number): it can't go in front of text.")
			return {}
		return {"t": "bool", "v": float(_num(a)) == 0.0}
	return _postfix()

func _postfix() -> Dictionary:
	var t := _take()
	var line: int = int(t.line)
	var v := {}
	match t.k:
		"num": v = {"t": "double" if t.get("float", false) else "int", "v": float(t.v) if t.get("float", false) else int(t.v)}
		"str": v = {"t": "strlit", "v": String(t.v)}
		"chr": v = {"t": "char", "v": String(t.v)}
		"op":
			if String(t.v) == "(":
				v = _expr()
				if not err.is_empty(): return {}
				if not _expect(")", ")"): return {}
			else:
				_error(line, "A value was expected here, not '%s'." % str(t.v))
				return {}
		"id":
			var name := String(t.v)
			if name == "true" or name == "false": v = {"t": "bool", "v": name == "true"}
			elif name == "endl" or name == "boolalpha":
				_error(line, "%s goes straight after <<: cout << %s;" % [name, "x << endl" if name == "endl" else "boolalpha"])
				return {}
			elif name == "std" and _is("::"):
				_error(line, "std:: goes before cout, string, endl or boolalpha.")
				return {}
			elif not vars.has(name):
				_error(line, _unknown(name))
				return {}
			else:
				var var_d: Dictionary = vars[name]
				var_d.reads += 1
				if var_d.value == null:
					_error(line, "The box '%s' is still empty. Give it a value when you make it: %s %s = ...;" % [name, var_d.type, name])
					return {}
				v = {"t": var_d.type, "v": var_d.value}
		"eof":
			_error(line, "The program ends in the middle of a line.")
			return {}
		_:
			_error(line, "A value was expected here.")
			return {}
	while err.is_empty() and _is("."):
		i += 1
		var m := _take()
		if v.t != "string":
			_error(line, ".%s() works on a string variable." % str(m.v))
			return {}
		if String(m.v) in ["length", "size"]:
			if not _expect("(", "("): return {}
			if not _expect(")", ")"): return {}
			v = {"t": "int", "v": String(v.v).length()}
		else:
			_error(line, ".%s isn't on your pages: try .length()." % str(m.v))
			return {}
	return v

func _numeric(t: String) -> bool:
	return t in ["int", "double", "char", "bool"]

func _num(a: Dictionary) -> Variant:
	match a.t:
		"char": return String(a.v).unicode_at(0)
		"bool": return 1 if a.v else 0
		"double": return float(a.v)
	return int(a.v)

func _binary(op: String, a: Dictionary, b: Dictionary, line: int) -> Dictionary:
	var stringy := ["string", "strlit"]
	if op == "+" and (a.t in stringy or b.t in stringy):
		if a.t == "strlit" and b.t == "strlit":
			_error(line, "Two \"quoted\" texts can't be added directly: put the first in a string variable.")
			return {}
		if a.t == "string" and (b.t in stringy or b.t == "char"): return {"t": "string", "v": String(a.v) + String(b.v)}
		if b.t == "string" and (a.t in stringy or a.t == "char"): return {"t": "string", "v": String(a.v) + String(b.v)}
		_error(line, "A string can be joined with + only to text or a char, not a %s." % (b.t if a.t in stringy else a.t))
		return {}
	if a.t in stringy or b.t in stringy:
		_error(line, "%s doesn't work on text: strings only join with +." % op)
		return {}
	var dbl: bool = a.t == "double" or b.t == "double"
	var x: Variant = _num(a)
	var y: Variant = _num(b)
	match op:
		"+": return {"t": "double" if dbl else "int", "v": float(x) + float(y) if dbl else int(x) + int(y)}
		"-": return {"t": "double" if dbl else "int", "v": float(x) - float(y) if dbl else int(x) - int(y)}
		"*": return {"t": "double" if dbl else "int", "v": float(x) * float(y) if dbl else int(x) * int(y)}
		"/":
			if not dbl and int(y) == 0:
				_error(line, "Dividing a whole number by 0 has no answer.")
				return {}
			return {"t": "double" if dbl else "int", "v": float(x) / float(y) if dbl else int(x) / int(y)} # whole numbers drop the fraction, toward 0
		"%":
			if dbl:
				_error(line, "% works on whole numbers only (int), not double.")
				return {}
			if int(y) == 0:
				_error(line, "% by 0 has no answer.")
				return {}
			return {"t": "int", "v": int(x) % int(y)}
	_error(line, "%s isn't supported." % op)
	return {}

func _compare(op: String, a: Dictionary, b: Dictionary, line: int) -> Dictionary:
	var stringy := ["string", "strlit"]
	var r := false
	if a.t in stringy or b.t in stringy:
		if not (a.t in stringy and b.t in stringy) or (a.t == "strlit" and b.t == "strlit"):
			_error(line, "Compare a string with a string (or \"text\"), and a char with a 'c'.")
			return {}
		var sa := String(a.v)
		var sb := String(b.v)
		match op:
			"==": r = sa == sb
			"!=": r = sa != sb
			"<": r = sa < sb
			">": r = sa > sb
			"<=": r = sa <= sb
			">=": r = sa >= sb
	else:
		var x := float(_num(a))
		var y := float(_num(b))
		match op:
			"==": r = x == y
			"!=": r = x != y
			"<": r = x < y
			">": r = x > y
			"<=": r = x <= y
			">=": r = x >= y
	return {"t": "bool", "v": r}

## A value stored into a variable of `type`: the conversions C++ makes, and the ones it refuses.
func _convert(e: Dictionary, type: String, line: int, init: bool, name: String) -> Variant:
	match type:
		"int":
			if e.t in ["string", "strlit"]: return _bad(line, "%s is an int: give it a whole number, not text." % name)
			return int(_num(e)) if e.t != "double" else int(float(e.v)) # 4.7 -> 4 (C++ drops the fraction)
		"double":
			if e.t in ["string", "strlit"]: return _bad(line, "%s is a double: give it a number like 2.5, not text." % name)
			return float(_num(e))
		"char":
			if e.t == "strlit": return _bad(line, "%s is a char, so it needs single quotes: '%s', not double quotes." % [name, String(e.v).left(1)])
			if e.t == "string": return _bad(line, "%s is a char: a string can't go in it." % name)
			if e.t == "char": return String(e.v)
			return char(int(_num(e)))
		"bool":
			if e.t in ["string", "strlit"]: return _bad(line, "%s is a bool: give it true or false." % name)
			return float(_num(e)) != 0.0
		"string":
			if e.t in ["string", "strlit"]: return String(e.v)
			if e.t == "char" and not init: return String(e.v)
			return _bad(line, "%s is a string: give it text in double quotes, like \"Ghoul\"." % name)
	return null

func _bad(line: int, message: String) -> Variant:
	_error(line, message)
	return null

## A problem's value (from the bank or a hidden set) for a variable of `type`, as the literal it stands for:
## numbers as numbers (4.7 stays 4.7 for an int: the declaration truncates it), a char as 'K', a string as "text".
static func typed_literal(x: Variant, type: String) -> Dictionary:
	match type:
		"char": return {"t": "char", "v": String(x).left(1)}
		"string": return {"t": "strlit", "v": String(x)}
		"bool": return {"t": "bool", "v": bool(x)}
	var f := float(x)
	return {"t": "int", "v": int(f)} if f == roundf(f) else {"t": "double", "v": f}

## What cout prints for a value.
func _text(e: Dictionary, ba := false) -> String:
	match e.t:
		"double": return fmt_double(float(e.v))
		"bool": return ("true" if e.v else "false") if ba else ("1" if e.v else "0")
		"char", "string", "strlit": return String(e.v)
	return str(int(e.v))

## cout's default for a double: 6 significant digits, trailing zeros dropped, scientific past 1e6 or under 1e-4.
static func fmt_double(x: float) -> String:
	if x == 0.0: return "0"
	var ax := absf(x)
	var ex := int(floor(log(ax) / log(10.0)))
	var mant := ax / pow(10.0, ex)
	if snappedf(mant, 0.00001) >= 10.0: # rounding to 6 digits carries over (9.999995 -> 10)
		ex += 1
	if ex < -5 or ex >= 6:
		var m := x / pow(10.0, ex)
		var ms := _strip(("%.5f" % m))
		return "%se%s%02d" % [ms, "-" if ex < 0 else "+", absi(ex)]
	var decimals := maxi(0, 5 - ex)
	return _strip(("%." + str(decimals) + "f") % x)

static func _strip(s: String) -> String:
	if s.contains("."):
		s = s.rstrip("0")
		if s.ends_with("."): s = s.left(s.length() - 1)
	return s

func _unknown(name: String) -> String:
	var best := ""
	var best_d := 3
	for k in vars:
		var d := _distance(name, String(k))
		if d < best_d:
			best_d = d
			best = String(k)
	if best != "": return "There's no box called '%s' yet. Did you mean '%s'?" % [name, best]
	if name in ["cout", "string", "endl", "boolalpha"]: return "'%s' needs using namespace std; (or std::%s)." % [name, name]
	return "There's no box called '%s' yet. Make it first, like int %s = 5;" % [name, name]

static func _distance(a: String, b: String) -> int:
	var prev: Array = range(b.length() + 1)
	for x in a.length():
		var cur: Array = [x + 1]
		for y in b.length():
			cur.append(mini(mini(int(prev[y + 1]) + 1, int(cur[y]) + 1), int(prev[y]) + (0 if a[x] == b[y] else 1)))
		prev = cur
	return int(prev[b.length()])

## g++ -Wall -Werror refuses a variable nothing reads: unused, or set but never used.
func _unused() -> void:
	for d in decls:
		var v: Dictionary = vars[d.name]
		if int(v.reads) == 0:
			_error(int(d.line), "You made the box '%s' but never used it. Print it, or take it out." % d.name)
			return
