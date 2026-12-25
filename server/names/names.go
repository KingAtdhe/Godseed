// Package names decides which names players and alliances may have, and cleans what they write.
package names

import (
	_ "embed"
	"errors"
	"strings"
	"unicode"
	"unicode/utf8"

	"golang.org/x/text/unicode/norm"
)

var (
	ErrLength = errors.New("the name is too short or too long")
	ErrChars  = errors.New("the name has characters that are not allowed")
	ErrMixed  = errors.New("the name mixes alphabets")
	ErrRude   = errors.New("the name is not allowed")
)

// look-alikes that would let somebody pass for another player
var twin = map[rune]rune{'0': 'o', '1': 'l', 'i': 'l', '3': 'e', '5': 's', '|': 'l', 'ı': 'l', 'ø': 'o', 'đ': 'd', 'ł': 'l',
	// Cyrillic and Greek letters that look Latin
	'а': 'a', 'е': 'e', 'о': 'o', 'р': 'p', 'с': 'c', 'х': 'x', 'у': 'y', 'к': 'k', 'м': 'm', 'т': 't', 'в': 'b', 'н': 'h', 'і': 'l', 'ѕ': 's', 'ј': 'j',
	'α': 'a', 'ο': 'o', 'ρ': 'p', 'ν': 'v', 'τ': 't', 'κ': 'k', 'ι': 'l', 'χ': 'x', 'υ': 'u', 'ε': 'e'}

// Clean brings a name to its one written form and checks it: min to max letters, letters of one alphabet, digits, and
// single spaces, dots, dashes and apostrophes between them. fold is the key two equal-looking names share.
func Clean(s string, min, max int) (name, fold string, err error) {
	if len(s) > max*16 || !utf8.ValidString(s) {
		return "", "", ErrChars
	}
	s = strings.TrimSpace(norm.NFC.String(s))
	n, marks := 0, 0
	var script *unicode.RangeTable
	last := ' '
	for _, r := range s {
		switch {
		case unicode.IsLetter(r):
			for _, t := range []*unicode.RangeTable{unicode.Latin, unicode.Cyrillic, unicode.Greek} {
				if unicode.Is(t, r) {
					if script != nil && script != t {
						return "", "", ErrMixed
					}
					script = t
				}
			}
			n, marks = n+1, 0
		case unicode.IsDigit(r):
			n, marks = n+1, 0
		case unicode.Is(unicode.Mn, r) || unicode.Is(unicode.Mc, r): // vowel signs and accents, never piled up
			if marks++; marks > 2 || (marks > 1 && script != nil) || last == ' ' {
				return "", "", ErrChars
			}
		case r == ' ' || r == '-' || r == '.' || r == '\'' || r == '_':
			if last == ' ' || last == '-' || last == '.' || last == '\'' || last == '_' {
				return "", "", ErrChars
			}
			n++
		default: // control, invisible, right-to-left marks, emoji, symbols
			return "", "", ErrChars
		}
		last = r
	}
	if n < min || n > max {
		return "", "", ErrLength
	}
	fold = Fold(s)
	if fold == "" {
		return "", "", ErrChars
	}
	return s, fold, nil
}

// Fold is the form names are compared in: no case, accents, spaces or look-alikes.
func Fold(s string) string {
	var b strings.Builder
	for _, r := range norm.NFKD.String(strings.ToLower(norm.NFKC.String(s))) {
		if !unicode.IsLetter(r) && !unicode.IsDigit(r) && !unicode.Is(unicode.Mc, r) {
			continue
		}
		if t, ok := twin[r]; ok {
			r = t
		}
		b.WriteRune(r)
	}
	return b.String()
}

// Filter is the hook for a profanity filter: it returns the text to show, and whether anything was hidden. A better
// one (a service, a list for each language) can take the place of Words without the world noticing.
type Filter interface {
	Clean(text string) (string, bool)
	Rude(name string) bool
}

//go:embed words.txt
var wordList string

// Words is the simple filter of this first version: a short list of words, matched as whole words in chat and
// anywhere in a name.
type Words struct{ set map[string]bool }

// NewWords reads one word a line.
func NewWords(more string) *Words {
	w := &Words{map[string]bool{}}
	for l := range strings.Lines(wordList + "\n" + more) {
		if l = strings.TrimSpace(l); l != "" && l[0] != '#' {
			w.set[Fold(l)] = true
		}
	}
	return w
}

func (w *Words) Clean(text string) (string, bool) {
	text = strings.ToValidUTF8(text, "")
	hit := false
	var b strings.Builder
	word := func(s string) {
		if s != "" && w.set[Fold(s)] {
			hit = true
			s = strings.Repeat("*", utf8.RuneCountInString(s))
		}
		b.WriteString(s)
	}
	start := 0
	for i, r := range text {
		if !unicode.IsLetter(r) && !unicode.IsDigit(r) && !unicode.IsMark(r) {
			word(text[start:i])
			b.WriteRune(r)
			start = i + utf8.RuneLen(r)
		}
	}
	word(text[start:])
	return b.String(), hit
}

func (w *Words) Rude(name string) bool {
	f := Fold(name)
	for k := range w.set {
		if len(k) >= 4 && strings.Contains(f, k) || f == k {
			return true
		}
	}
	return false
}

// Text cleans a line somebody wrote: valid UTF-8, no control characters, no direction tricks, at most max characters.
func Text(s string, max int) (string, bool) {
	if !utf8.ValidString(s) {
		return "", false
	}
	s = strings.Map(func(r rune) rune {
		switch {
		case r == '\n' || r == '\t':
			return ' '
		case unicode.IsControl(r), r >= 0x202A && r <= 0x202E, r >= 0x2066 && r <= 0x2069, r == 0xFEFF, r >= 0xE0000 && r <= 0xE007F:
			return -1
		}
		return r
	}, norm.NFC.String(s))
	s = strings.TrimSpace(s)
	return s, s != "" && utf8.RuneCountInString(s) <= max
}
