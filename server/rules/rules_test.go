package rules

import (
	"bytes"
	"encoding/json"
	"os"
	"os/exec"
	"path/filepath"
	"testing"
)

// TestRulesMatchGame dumps the rules from the game again and compares: it fails when somebody changed a number in the
// game (or edited rules.json) without running server/tools/export_rules.sh. It needs Godot (GODOT=...).
func TestRulesMatchGame(t *testing.T) {
	out := filepath.Join(t.TempDir(), "rules.json")
	cmd := exec.Command("sh", "../tools/export_rules.sh", out)
	b, err := cmd.CombinedOutput()
	if e, ok := err.(*exec.ExitError); ok && e.ExitCode() == 3 && os.Getenv("GODOT") == "" {
		t.Skip("Godot is not on this machine: set GODOT to check the rules against the game")
	}
	if err != nil {
		t.Fatalf("export failed: %v\n%s", err, b)
	}
	now, err := os.ReadFile(out)
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(now, rawRules) {
		t.Fatal("server/rules/rules.json is not what the game says now. Run server/tools/export_rules.sh, look at the diff and commit it.")
	}
}

func TestTables(t *testing.T) {
	if R.City.MarchCap[1] != 40 || R.Troops["Knights"].Cost[Ore] != 50 || len(R.Buildings["farm"].Levels.Time) != 26 {
		t.Fatal("tables not read as expected")
	}
	for id, b := range R.Buildings {
		for l := 2; l <= R.MaxLevel; l++ {
			if b.Levels.Time[l] <= b.Levels.Time[l-1] || b.Worth[l] < b.Worth[l-1] {
				t.Errorf("%s level %d is not dearer than the one before", id, l)
			}
		}
	}
	u := Units{}
	u[R.TroopIndex["Ram"]] = 3
	js, _ := json.Marshal(u)
	var back Units
	if string(js) != `{"Ram":3}` || json.Unmarshal(js, &back) != nil || back != u {
		t.Fatalf("units do not survive JSON: %s", js)
	}
	if json.Unmarshal([]byte(`{"Dragon":1}`), &back) == nil {
		t.Fatal("an unknown troop was read")
	}
}
