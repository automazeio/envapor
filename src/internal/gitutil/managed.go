package gitutil

import (
	"path/filepath"
	"strings"
)

// DefaultExclusions are the example/template files that must never be
// encrypted. They are conventionally committed as readable placeholders.
var DefaultExclusions = []string{".env.example", ".env.sample", ".env.template"}

// IsManagedName reports whether a path's base name is a managed .env file
// (".env" or ".env.*") that is not on the exclusion list.
func IsManagedName(path string, exclusions []string) bool {
	base := filepath.Base(path)
	if base != ".env" && !strings.HasPrefix(base, ".env.") {
		return false
	}
	for _, e := range exclusions {
		if base == e {
			return false
		}
	}
	return true
}

// ManagedFiles returns tracked and untracked (non-ignored) managed .env files.
func ManagedFiles(exclusions []string) ([]string, error) {
	out, err := runPaths("ls-files", "-z", "--cached", "--others", "--exclude-standard")
	if err != nil {
		return nil, err
	}
	return filterManaged(out, exclusions), nil
}

// IgnoredManagedFiles returns managed .env files that Git is currently ignoring
// (they would silently never be committed, which doctor should flag).
func IgnoredManagedFiles(exclusions []string) ([]string, error) {
	out, err := runPaths("ls-files", "-z", "--others", "--ignored", "--exclude-standard")
	if err != nil {
		return nil, err
	}
	return filterManaged(out, exclusions), nil
}

func filterManaged(paths []string, exclusions []string) []string {
	seen := map[string]bool{}
	var files []string
	for _, p := range paths {
		if p == "" || seen[p] {
			continue
		}
		if IsManagedName(p, exclusions) {
			seen[p] = true
			files = append(files, p)
		}
	}
	return files
}

// UnmanagedEnvFiles returns tracked and untracked files whose names suggest
// they hold environment secrets but that Envapor does not encrypt, such as
// "prod.env", ".env-staging" or ".envrc". Names that look like placeholders
// (containing "example", "sample" or "template") are skipped.
func UnmanagedEnvFiles(exclusions []string) ([]string, error) {
	paths, err := runPaths("ls-files", "-z", "--cached", "--others", "--exclude-standard")
	if err != nil {
		return nil, err
	}
	seen := map[string]bool{}
	var files []string
	for _, p := range paths {
		if seen[p] || IsManagedName(p, exclusions) || !looksLikeEnvFile(p) {
			continue
		}
		seen[p] = true
		files = append(files, p)
	}
	return files, nil
}

func looksLikeEnvFile(path string) bool {
	base := strings.ToLower(filepath.Base(path))
	for _, placeholder := range []string{"example", "sample", "template"} {
		if strings.Contains(base, placeholder) {
			return false
		}
	}
	return base == ".envrc" ||
		strings.HasPrefix(base, ".env-") ||
		strings.HasPrefix(base, ".env_") ||
		(strings.HasSuffix(base, ".env") && base != ".env")
}
