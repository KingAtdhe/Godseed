package names

import (
	"testing"
	"unicode/utf8"
)

func TestNames(t *testing.T) {
	good := []string{"Saba", "Kael Ashbrand", "Łukasz", "Иван", "Ελένη", "王小明", "राहुल", "O'Neil", "x-9", "José"}
	for _, n := range good {
		if _, _, err := Clean(n, 3, 16); err != nil {
			t.Errorf("%q refused: %v", n, err)
		}
	}
	bad := []string{"", "ab", "ABCDEFGHIJKLMNOPQ", "Sаba", "a\u200bbcd", "abc\u202edef", "ab  cd", "a🔥bc", "abc\x00", "-abc", "\xff\xfe\xfd", "aaa\u0301\u0301\u0301", "...", "<b>x</b>"}
	for _, n := range bad {
		if got, _, err := Clean(n, 3, 16); err == nil {
			t.Errorf("%q accepted as %q", n, got)
		}
	}
	a, fa, _ := Clean("Jose\u0301", 3, 16)
	b, fb, _ := Clean("José", 3, 16)
	if a != b || fa != fb {
		t.Error("two ways of writing é are two names")
	}
	for _, p := range [][2]string{{"Saba", "SABA"}, {"Saba", "S aba"}, {"Lord0", "LordO"}, {"Ivan", "lvan"}, {"саба", "caбa"}, {"Zoë", "Zoe"}} {
		if Fold(p[0]) != Fold(p[1]) {
			t.Errorf("%q and %q look alike but may both exist", p[0], p[1])
		}
	}
}

func TestFilter(t *testing.T) {
	w := NewWords("blip")
	if s, hit := w.Clean("What the FuCk, Blip!"); !hit || s != "What the ****, ****!" {
		t.Error(s)
	}
	if s, hit := w.Clean("Scunthorpe classic"); hit || s != "Scunthorpe classic" {
		t.Error("whole words only:", s)
	}
	if !w.Rude("xXFuckXx") || !w.Rude("Adm1n") || w.Rude("Saba") {
		t.Error("names")
	}
	if s, ok := Text("  hi\nthere\u202e ", 20); !ok || s != "hi there" {
		t.Errorf("%q", s)
	}
}

func FuzzClean(f *testing.F) {
	f.Add("Saba")
	f.Add("राहुल\u0301")
	w := NewWords("")
	f.Fuzz(func(t *testing.T, s string) {
		n, fold, err := Clean(s, 3, 16)
		w.Clean(s)
		if err != nil {
			return
		}
		if !utf8.ValidString(n) || fold == "" {
			t.Fatalf("%q gave %q %q", s, n, fold)
		}
		if again, f2, err := Clean(n, 3, 16); err != nil || again != n || f2 != fold {
			t.Fatalf("%q is not stable: %q %v", n, again, err)
		}
	})
}
