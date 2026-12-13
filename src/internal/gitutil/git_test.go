package gitutil

import (
	"os"
	"os/exec"
	"path/filepath"
	"testing"
)

func setupRepo(t *testing.T) string {
	t.Helper()
	root := t.TempDir()
	t.Chdir(root)
	for _, args := range [][]string{
		{"init", "-q"},
		{"config", "user.name", "Envapor Test"},
		{"config", "user.email", "envapor@example.invalid"},
	} {
		if out, err := exec.Command("git", args...).CombinedOutput(); err != nil {
			t.Fatalf("git %v: %v\n%s", args, err, out)
		}
	}
	return root
}

func TestCheckAttrBatch(t *testing.T) {
	root := setupRepo(t)
	if err := os.WriteFile(filepath.Join(root, ".gitattributes"), []byte(AttributesBlock(DefaultExclusions)), 0o644); err != nil {
		t.Fatal(err)
	}
	got, err := CheckAttrBatch("filter", []string{".env", ".env.example"})
	if err != nil {
		t.Fatal(err)
	}
	if got[".env"] != "envapor" {
		t.Fatalf(".env filter = %q, want envapor", got[".env"])
	}
	if got[".env.example"] == "envapor" {
		t.Fatalf(".env.example should be excluded, got %q", got[".env.example"])
	}
}

func TestShowStagedBatch(t *testing.T) {
	root := setupRepo(t)
	if err := os.WriteFile(filepath.Join(root, ".env"), []byte("A=1\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(root, ".env.prod"), []byte("B=2\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	if out, err := exec.Command("git", "add", ".env").CombinedOutput(); err != nil {
		t.Fatalf("git add: %v\n%s", err, out)
	}

	got, err := ShowStagedBatch([]string{".env", ".env.prod", ".env.missing"})
	if err != nil {
		t.Fatal(err)
	}
	if string(got[".env"]) != "A=1\n" {
		t.Fatalf("staged .env = %q, want A=1", got[".env"])
	}
	if _, ok := got[".env.prod"]; ok {
		t.Fatal(".env.prod is not staged and must be absent")
	}
	if _, ok := got[".env.missing"]; ok {
		t.Fatal(".env.missing must be absent")
	}
}

func TestPathListingsKeepNonASCIIPaths(t *testing.T) {
	root := setupRepo(t)
	// Git's default; set explicitly so a global core.quotePath=false cannot
	// mask the quoting that the listings must not depend on.
	if out, err := exec.Command("git", "config", "core.quotePath", "true").CombinedOutput(); err != nil {
		t.Fatalf("git config: %v\n%s", err, out)
	}
	// Git reports paths with forward slashes on every OS, including Windows.
	path := "services/café/.env"
	if err := os.MkdirAll(filepath.Join(root, "services", "café"), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(root, filepath.FromSlash(path)), []byte("SECRET=1\n"), 0o600); err != nil {
		t.Fatal(err)
	}

	managed, err := ManagedFiles(DefaultExclusions)
	if err != nil {
		t.Fatal(err)
	}
	if len(managed) != 1 || managed[0] != path {
		t.Fatalf("ManagedFiles() = %q, want [%q]", managed, path)
	}

	if out, err := exec.Command("git", "add", "--", path).CombinedOutput(); err != nil {
		t.Fatalf("git add: %v\n%s", err, out)
	}
	staged, err := StagedFiles()
	if err != nil {
		t.Fatal(err)
	}
	if len(staged) != 1 || staged[0] != path {
		t.Fatalf("StagedFiles() = %q, want [%q]", staged, path)
	}
	if _, err := ShowStaged(staged[0]); err != nil {
		t.Fatalf("ShowStaged(%q): %v", staged[0], err)
	}
}

func TestUnmanagedEnvFiles(t *testing.T) {
	root := setupRepo(t)
	for _, name := range []string{
		".env", ".env.prod", ".env.example", // managed or excluded
		"prod.env", ".env-staging", ".env_local", ".envrc", "config/secrets.env", // flagged
		"example.env", ".env-template", "README.md", "environment.go", // ignored
	} {
		p := filepath.Join(root, filepath.FromSlash(name))
		if err := os.MkdirAll(filepath.Dir(p), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(p, []byte("A=b\n"), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	got, err := UnmanagedEnvFiles(DefaultExclusions)
	if err != nil {
		t.Fatal(err)
	}
	want := map[string]bool{"prod.env": true, ".env-staging": true, ".env_local": true, ".envrc": true, "config/secrets.env": true}
	if len(got) != len(want) {
		t.Fatalf("UnmanagedEnvFiles() = %q, want %d files", got, len(want))
	}
	for _, f := range got {
		if !want[f] {
			t.Fatalf("UnmanagedEnvFiles() flagged %q; got %q", f, got)
		}
	}
}
