package server_test

import (
	"testing"
	"time"

	"github.com/a-mabe/choreban/server"
)

func noEnv(string) string { return "" }

func env(vars map[string]string) func(string) string {
	return func(k string) string { return vars[k] }
}

func TestConfigDefaults(t *testing.T) {
	cfg, err := server.LoadConfig(nil, noEnv)
	if err != nil {
		t.Fatal(err)
	}

	if cfg.Addr != ":8080" {
		t.Errorf("Addr = %q, want :8080", cfg.Addr)
	}
	if cfg.DBPath != "choreban.db" {
		t.Errorf("DBPath = %q, want choreban.db", cfg.DBPath)
	}
	if cfg.Location != time.Local {
		t.Errorf("Location = %v, want the machine's local timezone", cfg.Location)
	}
	if cfg.WebDir != "" {
		t.Errorf("WebDir = %q, want empty", cfg.WebDir)
	}
}

func TestConfigFromFlags(t *testing.T) {
	cfg, err := server.LoadConfig([]string{
		"-addr", "127.0.0.1:9000",
		"-db", "/srv/choreban/data.db",
		"-timezone", "Europe/London",
		"-web", "/srv/choreban/web",
	}, noEnv)
	if err != nil {
		t.Fatal(err)
	}

	if cfg.Addr != "127.0.0.1:9000" || cfg.DBPath != "/srv/choreban/data.db" || cfg.WebDir != "/srv/choreban/web" {
		t.Errorf("cfg = %+v", cfg)
	}
	if cfg.Location.String() != "Europe/London" {
		t.Errorf("Location = %v, want Europe/London", cfg.Location)
	}
}

func TestConfigFromEnvironment(t *testing.T) {
	cfg, err := server.LoadConfig(nil, env(map[string]string{
		"CHOREBAN_ADDR":     ":7000",
		"CHOREBAN_DB":       "/data/choreban.db",
		"CHOREBAN_TIMEZONE": "Asia/Tokyo",
		"CHOREBAN_WEB":      "/web",
	}))
	if err != nil {
		t.Fatal(err)
	}

	if cfg.Addr != ":7000" || cfg.DBPath != "/data/choreban.db" || cfg.WebDir != "/web" {
		t.Errorf("cfg = %+v", cfg)
	}
	if cfg.Location.String() != "Asia/Tokyo" {
		t.Errorf("Location = %v, want Asia/Tokyo", cfg.Location)
	}
}

func TestConfigFlagsOverrideEnvironment(t *testing.T) {
	cfg, err := server.LoadConfig([]string{"-addr", ":1111"}, env(map[string]string{"CHOREBAN_ADDR": ":2222"}))
	if err != nil {
		t.Fatal(err)
	}

	if cfg.Addr != ":1111" {
		t.Errorf("Addr = %q, want :1111", cfg.Addr)
	}
}

func TestConfigRejectsUnknownTimezone(t *testing.T) {
	_, err := server.LoadConfig([]string{"-timezone", "Mars/Olympus"}, noEnv)

	if err == nil {
		t.Fatal("LoadConfig succeeded, want an error")
	}
}
