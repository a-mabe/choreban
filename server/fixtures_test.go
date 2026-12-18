package server_test

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"testing"
)

// fixturesDir holds the shared JSON fixtures of API responses, also parsed
// by the Dart client tests, so the Go and Dart models stay in step (ADR 0004).
const fixturesDir = "../fixtures"

// assertMatchesFixture checks that a response body has the same shape as a
// fixture: the same object keys, the same JSON types, and array elements
// shaped like the fixture array's element at the same index, or its last
// element past the fixture's end (an empty fixture array only matches an
// empty array). So the Board's columns are each checked against their own
// column, and a list of Chores against its fixture's example Chores. Values
// themselves (ids, names, times) may differ; a fixture null only matches null.
func assertMatchesFixture(t *testing.T, res response, fixture string) {
	t.Helper()
	raw, err := os.ReadFile(filepath.Join(fixturesDir, fixture))
	if err != nil {
		t.Fatalf("read fixture: %v", err)
	}
	var want, got any
	if err := json.Unmarshal(raw, &want); err != nil {
		t.Fatalf("fixture %s is not valid JSON: %v", fixture, err)
	}
	if err := json.Unmarshal(res.Body, &got); err != nil {
		t.Fatalf("response is not valid JSON: %v; body %q", err, res.Body)
	}
	if err := sameShape("$", want, got); err != nil {
		t.Errorf("response does not match fixture %s: %v\nbody: %s", fixture, err, res.Body)
	}
}

func sameShape(path string, want, got any) error {
	switch w := want.(type) {
	case map[string]any:
		g, ok := got.(map[string]any)
		if !ok {
			return fmt.Errorf("%s: got %T, want object", path, got)
		}
		if wk, gk := keys(w), keys(g); fmt.Sprint(wk) != fmt.Sprint(gk) {
			return fmt.Errorf("%s: keys %v, want %v", path, gk, wk)
		}
		for k, v := range w {
			if err := sameShape(path+"."+k, v, g[k]); err != nil {
				return err
			}
		}
		return nil
	case []any:
		g, ok := got.([]any)
		if !ok {
			return fmt.Errorf("%s: got %T, want array", path, got)
		}
		if len(w) == 0 {
			if len(g) != 0 {
				return fmt.Errorf("%s: got %d elements, want empty array", path, len(g))
			}
			return nil
		}
		for i, v := range g {
			if err := sameShape(fmt.Sprintf("%s[%d]", path, i), w[min(i, len(w)-1)], v); err != nil {
				return err
			}
		}
		return nil
	default:
		if fmt.Sprintf("%T", want) != fmt.Sprintf("%T", got) {
			return fmt.Errorf("%s: got %T (%v), want %T", path, got, got, want)
		}
		return nil
	}
}

func keys(m map[string]any) []string {
	ks := make([]string, 0, len(m))
	for k := range m {
		ks = append(ks, k)
	}
	sort.Strings(ks)
	return ks
}
