class_name ReplyBuckets
extends Resource
## M60a (PLAN v10 0.10.3, "The reply matcher"): what the AI answers to a line the player typed.
## No language model: the text is lowercased, its accents dropped and its punctuation turned
## into spaces, then matched to a bucket by word lists (English and French), checked in
## `order`. Before the lists: EMPTY (nothing typed) and TOO_LONG (more than max_chars); after
## them: GIBBERISH (no listed word and a word no one can say) and FALLBACK.
##
## A list is "a|b|c": each entry a word or a phrase of words ("d accord", "bien sur"), matched
## on whole words of the normalized text. QUESTION also matches a "?" in the raw text.
##
## Each bucket holds several lines (Line syntax, the AI's lowercase S0 voice; drafts the owner
## edits), given in order by a counter the caller keeps (line_at / reply): no RNG, no state in
## this resource (it is loaded once and shared). Pure: it reads nothing else.
##
## Data: campaign/replies/replies.tres (DEFAULT_PATH).

const DEFAULT_PATH := "res://campaign/replies/replies.tres"

const YES := &"yes"
const NO := &"no"
const HELLO := &"hello"
const QUESTION := &"question"
const INSULT := &"insult"
const PRAISE := &"praise"
const NAME := &"name"
const GIBBERISH := &"gibberish"
const EMPTY := &"empty"
const TOO_LONG := &"too_long"
const FALLBACK := &"fallback"
## Every bucket, for problems() and the tests.
const BUCKETS: Array[StringName] = [YES, NO, HELLO, QUESTION, INSULT, PRAISE, NAME, GIBBERISH,
		EMPTY, TOO_LONG, FALLBACK]
## The buckets that have word lists (the others are found by rule).
const LISTED: Array[StringName] = [YES, NO, HELLO, QUESTION, INSULT, PRAISE, NAME]

## Accents and ligatures to their plain letters (after lower-casing).
const PLAIN := {"à": "a", "á": "a", "â": "a", "ã": "a", "ä": "a", "å": "a", "ç": "c",
		"è": "e", "é": "e", "ê": "e", "ë": "e", "ì": "i", "í": "i", "î": "i", "ï": "i",
		"ñ": "n", "ò": "o", "ó": "o", "ô": "o", "õ": "o", "ö": "o", "ù": "u", "ú": "u",
		"û": "u", "ü": "u", "ý": "y", "ÿ": "y", "œ": "oe", "æ": "ae", "ß": "ss"}
const VOWELS := "aeiouy"
## GIBBERISH: a word of this many consonants in a row (or a 3+ letter word with no vowel, or a
## letter typed this many times running) is a keyboard mash.
const MASH_RUN := 5
const MASH_REPEAT := 4

## The listed buckets in the order they are checked (the first match wins).
@export var order: PackedStringArray = ["insult", "hello", "name", "praise", "yes", "no", "question"]
## bucket -> "word|phrase|word" (normalized spelling: lower case, no accents, no punctuation).
@export var words: Dictionary[String, String] = {}
## bucket -> its lines, in the order the counter gives them (Line syntax).
@export var lines: Dictionary[String, PackedStringArray] = {}
## Longer than this (characters, the raw text trimmed) is TOO_LONG.
@export var max_chars := 80
## Words with no vowel that people do type ("hmm", "pff", "mdr"): never GIBBERISH.
@export var sayable := "hmm|hm|mmh|mm|pff|pfff|psst|brr|shh|grr|mdr|ptdr|xd|lmao|wtf|nvm|thx|pls|plz"


static func load_default() -> ReplyBuckets:
	return load(DEFAULT_PATH) as ReplyBuckets


## "Ça va, l'IA ?!" -> "ca va l ia": lower case, accents dropped, anything that is not a
## letter or a digit a space, the spaces collapsed.
static func normalize(text: String) -> String:
	var low := text.to_lower()
	var out := ""
	for i in low.length():
		var ch := low[i]
		if PLAIN.has(ch):
			out += String(PLAIN[ch])
		elif (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		else:
			out += " "
	return " ".join(out.split(" ", false))


## The bucket for `text`. `first`: buckets checked before the others (an ask that waits for a
## yes checks YES first: "yes, idiot" passes).
func bucket_of(text: String, first: Array[StringName] = []) -> StringName:
	var raw := text.strip_edges()
	var norm := normalize(raw)
	if norm == "" and not raw.contains("?"):
		return EMPTY
	if raw.length() > max_chars:
		return TOO_LONG
	var padded := " " + norm + " "
	var checked: Array[StringName] = []
	for b in first:
		checked.append(b)
	for b in order:
		if not StringName(b) in checked:
			checked.append(StringName(b))
	for b in checked:
		if b == QUESTION and raw.contains("?"):
			return QUESTION
		if has_word(padded, b):
			return b
	if is_gibberish(norm):
		return GIBBERISH
	return FALLBACK


## `padded` (" " + normalized + " ") holds one of bucket `b`'s words or phrases.
func has_word(padded: String, b: StringName) -> bool:
	for w in String(words.get(String(b), "")).split("|", false):
		var entry := normalize(w)
		if entry != "" and padded.contains(" " + entry + " "):
			return true
	return false


## No word anyone says: a long run of consonants, a 3+ letter word with no vowel, or one letter
## typed again and again ("asdfgh", "xkcd", "jjjj"); `sayable` words ("hmm", "mdr") are not.
func is_gibberish(norm: String) -> bool:
	var ok := sayable.split("|", false)
	for word in norm.split(" ", false):
		if word.is_valid_int() or word in ok:
			continue
		var run := 0
		var vowels := 0
		var same := 1
		for i in word.length():
			var ch := word[i]
			if VOWELS.contains(ch):
				vowels += 1
				run = 0
			elif ch < "0" or ch > "9":
				run += 1
				if run >= MASH_RUN:
					return true
			same = same + 1 if i > 0 and word[i - 1] == ch else 1
			if same >= MASH_REPEAT:
				return true
		if vowels == 0 and word.length() >= 3:
			return true
	return false


## Bucket `b`'s line number `n` (wrapping), or "" when it has none.
func line_at(b: StringName, n: int) -> String:
	var list: PackedStringArray = lines.get(String(b), PackedStringArray())
	if list.is_empty():
		return ""
	return list[posmod(n, list.size())]


## The reply to `text`: its bucket's next line by the caller's `counts` (bucket -> lines given),
## which it moves on by one. An empty bucket falls back to FALLBACK's lines.
func reply(text: String, counts: Dictionary, first: Array[StringName] = []) -> String:
	var b := bucket_of(text, first)
	if (lines.get(String(b), PackedStringArray()) as PackedStringArray).is_empty():
		b = FALLBACK
	var n := int(counts.get(b, 0))
	counts[b] = n + 1
	return line_at(b, n)


## Everything wrong with the data: an unknown bucket in `order` or `words`, a listed bucket
## missing from `order`, a bucket with no lines, a line that does not parse.
func problems() -> Array[String]:
	var out: Array[String] = []
	for b in order:
		if not StringName(b) in LISTED:
			out.append("replies: '%s' in order is not a listed bucket" % b)
	for b in LISTED:
		if not String(b) in order:
			out.append("replies: bucket '%s' is not in order" % b)
		if String(words.get(String(b), "")).strip_edges() == "":
			out.append("replies: bucket '%s' has no words" % b)
	for k: String in words:
		if not StringName(k) in LISTED:
			out.append("replies: words for unknown bucket '%s'" % k)
	for b in BUCKETS:
		var list: PackedStringArray = lines.get(String(b), PackedStringArray())
		if list.is_empty():
			out.append("replies: bucket '%s' has no lines" % b)
		for src in list:
			var l := Line.parse(src)
			if l.problem != "":
				out.append("replies: %s" % l.problem)
			elif l.when != &"":
				out.append("replies: '%s' has a condition (replies have none)" % src)
	for k: String in lines:
		if not StringName(k) in BUCKETS:
			out.append("replies: lines for unknown bucket '%s'" % k)
	return out
