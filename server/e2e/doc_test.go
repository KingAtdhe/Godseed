package e2e

import (
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"testing"

	"godseed/server/gate"
	"godseed/server/sim"
)

// TestProtocolDocument: PROTOCOL.md names every command and every error code there is.
func TestProtocolDocument(t *testing.T) {
	b, err := os.ReadFile("../PROTOCOL.md")
	if err != nil {
		t.Fatal(err)
	}
	doc := string(b)
	for _, c := range append(sim.Commands(), "hello", "purchase", "time", "token", "account_delete") {
		if !strings.Contains(doc, "`"+c+"`") {
			t.Errorf("command %s is not described", c)
		}
	}
	src := ""
	for _, f := range []string{"../sim/types.go", "../gate/gate.go"} {
		b, _ := os.ReadFile(f)
		src += string(b)
	}
	for _, m := range regexp.MustCompile(`\bE[A-Z]\w+\s+= "(\w+)"|(?:fail|refuse)\((?:r\.ID, )?"(\w+)"`).FindAllStringSubmatch(src, -1) {
		if code := m[1] + m[2]; !strings.Contains(doc, "`"+code+"`") {
			t.Errorf("error code %s is not described", code)
		}
	}
	for _, f := range []string{"../sim/city.go", "../sim/march.go", "../sim/social.go", "../sim/cmd.go", "../sim/world.go", "../sim/view.go", "../sim/shop.go", "../sim/season.go", "../sim/place.go", "../sim/rally.go", "../sim/divine.go", "../sim/champion.go"} {
		b, _ := os.ReadFile(f)
		for _, m := range regexp.MustCompile(`(?:push\([\w.]+, |toAll\(|Send\()"(\w+)"`).FindAllStringSubmatch(string(b), -1) {
			if !strings.Contains(doc, "`"+m[1]+"`") {
				t.Errorf("push %s is not described", m[1])
			}
		}
	}
}

// TestGodotSpeaksIt lets Godot's own WebSocketPeer sign in, play and resume (tools/godot_smoke.gd).
func TestGodotSpeaksIt(t *testing.T) {
	godot := os.Getenv("GODOT")
	if godot == "" {
		godot = "/home/claude/godot/Godot_v4.3-stable_linux.x86_64"
	}
	if _, err := os.Stat(godot); err != nil {
		t.Skip("Godot is not on this machine: set GODOT")
	}
	s := serve(t, gate.Config{})
	s.player("Neighbour") // so that somebody else is in the world
	dir := t.TempDir()
	os.WriteFile(filepath.Join(dir, "project.godot"), []byte("config_version=5\n"), 0o600)
	b, _ := os.ReadFile("../tools/godot_smoke.gd")
	os.WriteFile(filepath.Join(dir, "smoke.gd"), b, 0o600)
	cmd := exec.Command(godot, "--headless", "--path", dir, "-s", "smoke.gd", "--", s.url)
	cmd.Env = append(os.Environ(), "XDG_DATA_HOME="+dir)
	out, err := cmd.CombinedOutput()
	if err != nil || !strings.Contains(string(out), "SMOKE OK") {
		t.Fatalf("%v\n%s", err, out)
	}
	t.Log(strings.TrimSpace(string(out)))
	s.sound()
}
