# -*- coding: utf-8 -*-
"""Every encounter fault that a machine can find, so a human never has to.

Written after four encounters were reviewed by hand and five of the six problems
found turned out to be patterns rather than judgement calls:

    a dominated choice          -- pattern
    credits with nobody to pay  -- pattern
    an untagged walk-away       -- pattern
    an encounter taking from the hold -- pattern
    a ship and a person sharing one pronoun -- pattern
    a clause that needs a second read -- NOT a pattern, and the only one worth
                                         a person's time

Since Nov 15 it also holds the text to Jon's short style (check 9): the body is
one sentence, each result is one sentence, nothing is in quotes, and no
"megafauna". The old floor (bodies of 300 characters or more) is gone; it
pushed writers toward the long prose Jon ruled out.

Run:  python tools/encounter_lint.py [--strict]

`--strict` exits non-zero on ERRORs, for the gate. Without it, everything is a
report.
"""
import io
import os
import re
import sys
import collections

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# The encounters are authored in OptionsPart01..NN.gd, joined in number order by
# OptionTable._authored, so sorted names are the table's order.
SRC = os.path.join(ROOT, "tkg", "scripts", "systems", "options")

# The steep ladder, from the ruling. Index by tier 1..5.
CHECK_BAND = {1: (3, 4), 2: (4, 5), 3: (5, 6), 4: (6, 7), 5: (7, 8)}
PAY = [0, 1.0, 1.8, 3.0, 4.7, 7.2]
TOLL = [0, 1.0, 1.9, 3.0, 4.3, 5.8]
CRD_MAX = [0, 40, 70, 110, 170, 260]
HULL_MAX = [0, 6, 10, 15, 20, 28]
# The short style (Jon, Nov 15; tk-scratch/textcut/pilot2/pilot2.md is the
# approved example). Reading is a chore: the body is ONE sentence, each result
# ONE sentence. The pilot's 14 bodies run 16 to 20 words; past 30 is a body
# doing a result's job. (prose_grade.py's 22-word sentence cap usually fires
# first; this one says why in the short style's own words.)
BODY_WORDS_MAX = 30
LABEL_WORDS_MAX = 5     # 2-5 words; the pilot's "Decline" shows one is fine
TIER_NAME = ["", "EASY", "ROUGH", "HARD", "BRUTAL", "LETHAL"]

# What every named material is worth, read off the table rather than guessed.
VALUE = {}
_mt = os.path.join(ROOT, "tkg", "scripts", "systems", "MaterialTable.gd")
if os.path.exists(_mt):
	for _m in re.finditer(
			r'\{id = &"([a-z_]+)".*?value = (\d+)',
			io.open(_mt, encoding="utf-8").read(), re.S):
		VALUE[_m.group(1)] = int(_m.group(2))

# Every malfunction id, read off the table (`Database.MALFUNCTIONS`), for check 11.
MALF_IDS = set()
_db = os.path.join(ROOT, "tkg", "scripts", "autoload", "Database.gd")
if os.path.exists(_db):
	_rows = re.search(r"const MALFUNCTIONS: Array = \[(.*?)\n\]", io.open(_db, encoding="utf-8").read(), re.S)
	if _rows:
		MALF_IDS = set(re.findall(r'\[&"([a-z_]+)",', _rows.group(1)))
# A choice's malfunction (Jon, Dec 8): a price on a plain choice, a botch's cost on a check.
MALF = re.compile(r'\bmalfunction = &"([a-z_]*)"')

# A walk-away by its label. Declining a thing must not spend the encounter.
WALK = re.compile(
	r"^(leave|let|decline|pass|wave|ignore|refuse|walk|hold off|say no|"
	r"keep (going|clear)|do not|don't|stay out|give it a miss|move on)\b", re.I)

# Somebody is present to hand over money.
PERSON = re.compile(
	r"\b(she|he|her|his|they|them|their|crew|master|clerk|pilot|somebody|"
	r"someone|courier|buyer|dockmaster|hail|hails|hailing|voice|asks|offers|"
	r"wants|says|tells|woman|man|captain|owner|foreman|broker|agent|"
	r"quartermaster|trader|smuggler|patrol|inspector|"
	# the short style (Nov 15) names the payer in a word or two
	r"hunters?|customs|people|crews|pilots|traders|buyers)\b", re.I)

# Paid by a sale the result names, with nobody in the body (Jon, Dec 18:
# "proof of ownership" over "proof that it is the owner").
SOLD_ON = {"still_under_warranty"}

# A vessel, for the pronoun-slide check.
VESSEL = re.compile(r"\b(barge|hauler|cutter|freighter|hull|ship|tug|skiff|"
	r"lighter|tender|relay|station|dock|rig|yard)\b", re.I)


# A sentence ends at . ! or ? before the next word. A semicolon or a dash
# between clauses fakes one sentence out of two (Jon's tell: a statement, then
# a short punchline), so each counts as a break here.
_STOP = re.compile(r"(?<=[.!?])\s+(?=\S)|\s*;\s*|\s+[-–—]{1,2}\s+|—")
# Somebody's words in the text. The tag sits pinned under the thing on screen,
# so a quote reads as the thing talking. Describe; never voice.
QUOTE = re.compile(r"\\\"|[“”]|(?:^|\s)'[A-Za-z][^']*[.,!?]'(?=\s|$)")
# A number the result row already prints (credits, fuel, hull, DATA).
ROW_NUMBER = re.compile(
	r"\b(\d+|one|two|three|four|five|six|seven|eight|nine|ten|twenty|thirty|"
	r"forty|fifty|hundred)\s+(credits?|fuel|hull|data|points? of hull)\b", re.I)
# A death line, the second argument to take_hull_damage.
DEATH = re.compile(r'take_hull_damage\([^,]+, "((?:[^"\\]|\\.)*)"')
STR = r'"((?:[^"\\]|\\.)*)"'


NAMED_ID = re.compile(r'material_id = (?:&"[a-z_]+"|\[[^\]]*\])')


def named_ids(chunk):
	"""The ids an outcome pays by name: `material_id` is one id or a list (OptionTable.named_ids)."""
	return [x for m in NAMED_ID.finditer(chunk) for x in re.findall(r'&"([a-z_]+)"', m.group(0))]


def sentences_in(text):
	"""How many sentences a string reads as, a semicolon or dash a break."""
	t = text.replace("\\n", " ").strip()
	return len([s for s in _STOP.split(t) if re.search(r"[A-Za-z]", s)]) if t else 0


def results_of(chunk):
	"""(outcome, text) for each result text in one choice. A comet's result is
	one text per spot, `CometPath.by_spot([...])`; each one is a result."""
	out = []
	for m in re.finditer(r"\b(effect|met|clean|partial|botched) = func\(", chunk):
		nxt = re.search(r"\b(effect|met|clean|partial|botched) = func\(", chunk[m.end():])
		part = chunk[m.end():m.end() + nxt.start() if nxt else len(chunk)]
		t = re.search(r"return \{text = " + STR, part)
		if t:
			out.append((m.group(1), t.group(1)))
			continue
		spots = re.search(r"return \{text = CometPath\.by_spot\(\[(.*?)\]\)", part, re.S)
		if spots:
			for k, s in enumerate(re.findall(STR, spots.group(1))):
				out.append(("%s spot %d" % (m.group(1), k + 1), s))
	return out


def _key(entry):
	"""id + message. Deliberately NOT the line number: everything shifts when an
	encounter above it is edited, and a baseline that decays on every edit is a
	baseline nobody trusts."""
	parts = entry.split(None, 2)
	return "%s %s" % (parts[1], parts[2]) if len(parts) > 2 else entry


def tier(d):
	return max(1, min(5, (d + 1) // 2))


def sources():
	"""(file name, text) for each authored file, in table order."""
	return [(n, io.open(os.path.join(SRC, n), encoding="utf-8").read())
		for n in sorted(os.listdir(SRC)) if n.endswith(".gd")]


def encounters():
	"""(id, block, line, file name) for each encounter, in table order."""
	for fname, src in sources():
		lines = src.split("\n")
		st = [(m.group(1), n) for n, l in enumerate(lines)
			for m in [re.match(r'\t*id = &"([a-z_]+)",\s*$', l)] if m]
		for k, (eid, n) in enumerate(st):
			end = st[k + 1][1] if k + 1 < len(st) else len(lines)
			yield eid, "\n".join(lines[n:end]), n + 1, fname


def choices_of(blk):
	"""Each choice as (label, chunk)."""
	out = []
	for m in re.finditer(r"\n\t{4}\{label = \"(.*?)\"", blk):
		start = m.start()
		nxt = blk.find('\n\t\t\t\t{label = ', m.end())
		out.append((m.group(1), blk[start:nxt if nxt > 0 else len(blk)]))
	return out


# An outcome callable, by the key it sits under.
OUTCOME = re.compile(r"\b(effect|met|clean|partial|botched) = func\(")
DRAIN = "Run.drain_fuel(OptionTable.science_fuel())"


def science_faults(blk, tags, chs):
	"""Check 10 (science; Jon, Nov 28, direction A): a science event is a place, not a trade.
	One line that burns the reading's fuel and goes to the desk, whose game pays a material.
	No DATA, no credits line, no hidden check. The screen, the fuel gate and the sim pilot read
	it off its plain keys without running it."""
	out = []
	if "science" not in tags:
		if re.search(r"burns = true|reads = ", blk):
			out.append("burns fuel for a reading, and is not tagged science")
		return out
	site = re.search(r'\n\t+site = &"([a-z_]+)"', blk)
	if not site or site.group(1) not in ("barren", "belt", "comet"):
		out.append("a science event sits on site barren, belt or comet (%s)"
			% (site.group(1) if site else "no site"))
	for k in ("min_danger", "max_danger"):
		if not re.search(r"\n\t+%s = \d+" % k, blk):
			out.append("a science event names its %s" % k)
	if re.search(r"add_data|reading\(", blk):
		out.append("a science event pays DATA; DATA is gone (Nov 28)")
	if len(chs) != 1:
		out.append("a science event has exactly one line (it has %d)" % len(chs))
	for label, chunk in chs:
		if "burns = true" not in chunk or not re.search(r"reads = 1\b", chunk):
			out.append('"%s" is a reading: burns = true, reads = 1' % label)
		calls = len(OUTCOME.findall(chunk))
		if chunk.count(DRAIN) != calls:
			out.append('"%s" burns fuel, and %d of its %d outcomes call %s'
				% (label, chunk.count(DRAIN), calls, DRAIN))
		if "check = {" in chunk:
			out.append('"%s" hides a check behind a reading' % label)
		if "add_credits" in chunk:
			out.append('"%s" pays credits; a reading pays a material at the desk' % label)
	return out


TAGS = re.compile(r'&"(quest|fight|hazard|salvage|signal|contract|science)"')


def _sub1(s, old, new, start=0):
	"""s with the first `old` at or after `start` made `new`, or None."""
	i = s.find(old, start)
	return None if i < 0 else s[:i] + new + s[i + len(old):]


def science_selfcheck():
	"""Check 10 run on broken copies of the table's first science event, every
	run: each break must raise a fault the event does not have, so a check that
	stops seeing one fails `--strict` here and not after a bad event lands.
	Returns the breaks it missed."""
	blk = next((b for _e, b, _l, _f in encounters()
		if "science" in set(TAGS.findall(b))), None)
	if blk is None:
		return ["no science event in the table to break"]

	def faults(b):
		return science_faults(b, set(TAGS.findall(b)), choices_of(b))

	base = len(faults(blk))
	site = re.search(r'site = &"[a-z_]+"', blk)
	burns = re.search(r"burns = true", blk)
	breaks = {
		"a burns line's drain taken out": _sub1(blk, DRAIN, ""),
		"a check behind the reading":
			_sub1(blk, "burns = true,", "burns = true, check = {attr = &\"thermal\", need = 4},"),
		"the site moved off barren and belt":
			blk.replace(site.group(0), 'site = &"planet"', 1) if site else None,
		"a credits line paying": _sub1(blk, DRAIN, DRAIN + "\n\t\t\t\t\tRun.add_credits(10)"),
		"DATA paid": _sub1(blk, DRAIN, DRAIN + "\n\t\t\t\t\tRun.add_data(3)"),
		"the science tag taken off": _sub1(blk, '&"science"', '&"signal"'),
		"not a reading": blk.replace(burns.group(0), "burns = false", 1) if burns else None,
	}
	return [name for name, b in breaks.items() if b is None or len(faults(b)) <= base]


def main():
	errors, warns = [], []
	seen = 0

	for eid, blk, ln, fname in encounters():
		seen += 1
		lo = re.search(r"min_danger = (\d+)", blk)
		hi = re.search(r"max_danger = (\d+)", blk)
		lo = int(lo.group(1)) if lo else 1
		hi = int(hi.group(1)) if hi else 10
		tlo, thi = tier(lo), tier(hi)
		tags = set(TAGS.findall(blk))
		bm = re.search(r'body = "(.*?)",\n', blk, re.S)
		body = bm.group(1) if bm else ""
		chs = choices_of(blk)

		def err(msg):
			errors.append("%s:%d  %-22s %s" % (fname, ln, eid, msg))

		def warn(msg):
			warns.append("%s:%d  %-22s %s" % (fname, ln, eid, msg))

		# --- 1. nothing reaches into the hold ---------------------------
		if "consume_material_tier" in blk:
			err("takes from the hold by TIER -- the player never picks which item")

		# --- 2. a decline must not spend the encounter ------------------
		for label, chunk in chs:
			if WALK.match(label.strip()) and "stay = true" not in chunk:
				err('walk-away "%s" is not tagged `stay = true`' % label)

		# --- 3. credits need somebody to hand them over -----------------
		pays = re.findall(r"Run\.add_credits\(OptionTable\.purse\((\d+)\)", blk)
		if pays and not PERSON.search(body) and not (tags & {"contract"}) \
				and eid not in SOLD_ON:
			err("pays credits with nobody in the body to pay them (%s)"
				% ",".join(sorted(tags) or ["untagged"]))

		# --- 4. checks sit in their tier's band -------------------------
		for a, v in re.findall(r'attr = &"([a-z_]+)", need = (\d+)', blk):
			v = int(v)
			band = CHECK_BAND[thi]
			if v < CHECK_BAND[tlo][0] or v > band[1]:
				warn("check %s %d outside the band for its tiers (%d..%d)"
					% (a, v, CHECK_BAND[tlo][0], band[1]))

		# --- 5. payouts and tolls stay under their ceiling --------------
		for p in pays:
			if round(int(p) * PAY[thi]) > CRD_MAX[thi]:
				warn("pays %d at its deepest tier, ceiling is %d"
					% (round(int(p) * PAY[thi]), CRD_MAX[thi]))
		for t in re.findall(r"OptionTable\.toll\((\d+)\)", blk):
			if round(int(t) * TOLL[thi]) > HULL_MAX[thi]:
				warn("hits for %d at its deepest tier, ceiling is %d"
					% (round(int(t) * TOLL[thi]), HULL_MAX[thi]))

		# --- 6. no choice that costs nothing and gives nothing ----------
		# unless it is a tagged walk-away, which is never dominated: it keeps
		# the encounter open, and that is a reason to pick it.
		for label, chunk in chs:
			if "stay = true" in chunk:
				continue
			moves = re.search(
				r"add_credits|take_hull_damage|heat \+=|Run\.fuel|Run\.drain_fuel|material|"
				r"module = true|fight = true|place =|find_hull|add_data|reading\(|"
				# a malfunction it lodges is a cost (`OptionTable.lodge`)
				r"malfunction = &|"
				# readying a signed contract is the gain a job's pickup exists for
				r"reach_contract_target", chunk)
			if not moves and "check" not in chunk:
				err('choice "%s" costs nothing and gives nothing, and is not a '
					"tagged walk-away" % label)

		# --- 7. a deep branch paying only a CHEAP named material --------
		#
		# Value-aware, and it has to be. The first version fired on any
		# named-only branch and flagged `LAST BROADCAST` -- artifact tier, 150,
		# a perfectly good LETHAL payout. The fault is not "named", it is
		# "named and worth less than the tier pays", which is what happened to
		# `survey_film` at 35 in a band that pays 170-260.
		if thi >= 4:
			for label, chunk in chs:
				named = named_ids(chunk)
				if not named or re.search(
						r'material = &"|add_credits|module = true', chunk):
					continue
				worth = sum(VALUE.get(x, 0) for x in named)
				floor = CRD_MAX[thi] // 3
				if worth < floor:
					warn('"%s" pays only %d in named materials; %s pays %d-%d, '
						"and a named value never grades with depth"
						% (label, worth, TIER_NAME[thi],
							CRD_MAX[thi] // 3, CRD_MAX[thi]))

		# --- 8. one pronoun, two referents ------------------------------
		if VESSEL.search(body) and re.search(r"\b(her|she)\b", body, re.I):
			# a vessel called `her` AND a person called `she` in one paragraph
			if re.search(r"\b(her|its)\s+(master|pilot|crew|owner)\b", body, re.I):
				warn("a vessel and a person may be sharing a pronoun -- read it")

		# --- 9. the short style (Jon, Nov 15) ----------------------------
		# One sentence to open, one per result, nobody's words in quotes.
		# Errors where the rule is plain to a machine; the word budgets and
		# the row's numbers are for reading.
		n = sentences_in(body)
		if n > 1:
			err("body runs %d sentences; the opening is one" % n)
		words = len(re.findall(r"[A-Za-z0-9']+", body))
		if words > BODY_WORDS_MAX:
			warn("body is %d words; one plain sentence, about %d at most"
				% (words, BODY_WORDS_MAX))
		if QUOTE.search(body):
			err("body quotes somebody; describe, never voice")
		for label, chunk in chs:
			if len(label.split()) > LABEL_WORDS_MAX:
				warn('label "%s" is %d words; labels run 2-%d'
					% (label, len(label.split()), LABEL_WORDS_MAX))
			for outcome, text in results_of(chunk):
				n = sentences_in(text)
				if n > 1:
					err('"%s" %s runs %d sentences; a result is one'
						% (label, outcome, n))
				if QUOTE.search(text):
					err('"%s" %s quotes somebody; describe, never voice'
						% (label, outcome))
				row = ROW_NUMBER.search(text)
				if row:
					warn('"%s" %s says "%s"; the result row already shows it'
						% (label, outcome, row.group(0)))
		for line in DEATH.findall(blk):
			if sentences_in(line) > 1:
				warn('death line "%s" is more than one sentence' % line[:60])
		if re.search(r"megafauna", blk, re.I):
			err('says "megafauna"; the word is "leviathan"')

		# --- 10. a science event is one reading, paid at the desk -------
		for e in science_faults(blk, tags, chs):
			err(e)

		# --- 11. a malfunction names a real one, and a check lodges it on a botch
		for label, chunk in chs:
			for mid in MALF.findall(chunk):
				if MALF_IDS and mid not in MALF_IDS:
					err('"%s" lodges "%s", which is not a malfunction (Database.MALFUNCTIONS)' % (label, mid))
				if "stay = true" in chunk:
					err('"%s" is a walk-away and lodges a malfunction' % label)
				if "check = {" in chunk and "botched = func(" not in chunk:
					err('"%s" lodges a malfunction on a botch but has no botched band' % label)
			if "add_dross" in chunk:
				err('"%s" calls add_dross; name it as `malfunction = &"id"` so its tag shows the price' % label)

	# --- the baseline -----------------------------------------------------
	#
	# `--strict` has to be usable on the day it is written or nobody adopts it.
	# The table had 35 findings the moment the linter existed, so a gate that
	# failed on all of them was a gate that could only ever be switched on after
	# a cleanup nobody had time for -- and meanwhile eighty new encounters would
	# arrive ungated.
	#
	# So: known findings are recorded once, and `--strict` fails only on ones
	# that are NOT in that record. Old debt stays visible in the plain report and
	# stops blocking new work. `--baseline` re-records after a genuine fix.
	base = set()
	bp = os.path.join(ROOT, "tools", "encounter_lint_baseline.txt")
	if os.path.exists(bp):
		base = set(l.strip() for l in io.open(bp, encoding="utf-8")
			if l.strip() and not l.startswith("#"))
	if "--baseline" in sys.argv:
		io.open(bp, "w", encoding="utf-8", newline="\n").write(
			"# Findings that predate the linter. `--strict` ignores these\n"
			"# and fails on anything new. Re-record with --baseline after a\n"
			"# real fix.\n"
			+ "\n".join(sorted(_key(e) for e in errors)) + "\n")
		print("baselined %d findings" % len(errors))
		return 0
	fresh = [e for e in errors if _key(e) not in base]

	print("%d encounters checked" % seen)
	print()
	if errors:
		print("ERRORS  (%d, of which %d are new since the baseline)"
			% (len(errors), len(fresh)))
		for e in errors:
			print("  %s%s" % ("NEW  " if _key(e) not in base else "     ", e))
		print()
	if warns:
		print("REVIEW  (%d) -- worth a look, not automatically wrong" % len(warns))
		for w in warns:
			print("  " + w)
		print()
	# --- check 10 on itself: each break of a science event must be seen --
	missed = science_selfcheck()
	if missed:
		print("SELF-CHECK  check 10 missed %d break(s) of a science event:" % len(missed))
		for m in missed:
			print("  " + m)
		print()
	if not errors and not warns and not missed:
		print("clean")
	return 1 if ((fresh or missed) and "--strict" in sys.argv) else 0


if __name__ == "__main__":
	sys.exit(main())
