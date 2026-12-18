package server

import (
	"flag"
	"fmt"
	"time"
)

// Config is how the person running the server sets it up. Each setting comes
// from a command-line flag, else an environment variable, else a default.
type Config struct {
	Addr     string         // -addr, CHOREBAN_ADDR: listen address (default ":8080")
	DBPath   string         // -db, CHOREBAN_DB: SQLite file (default "choreban.db")
	Location *time.Location // -timezone, CHOREBAN_TIMEZONE: IANA name of the Household timezone (default: the machine's)
	WebDir   string         // -web, CHOREBAN_WEB: Flutter web build directory (default: none, serves a placeholder)

	// DevCORSOrigin (-dev-cors, CHOREBAN_DEV_CORS) is the one browser origin,
	// such as http://localhost:5050, allowed to call the API from another
	// address. For developing the web app only; default: none.
	DevCORSOrigin string
}

// LoadConfig reads the configuration from command-line arguments (without
// the program name) and environment variables, read through getenv.
func LoadConfig(args []string, getenv func(string) string) (Config, error) {
	or := func(key, fallback string) string {
		if v := getenv(key); v != "" {
			return v
		}
		return fallback
	}
	var cfg Config
	var timezone string
	fs := flag.NewFlagSet("choreban", flag.ContinueOnError)
	fs.StringVar(&cfg.Addr, "addr", or("CHOREBAN_ADDR", ":8080"), "listen address")
	fs.StringVar(&cfg.DBPath, "db", or("CHOREBAN_DB", "choreban.db"), "path to the SQLite database file")
	fs.StringVar(&timezone, "timezone", or("CHOREBAN_TIMEZONE", ""), "Household timezone, e.g. Europe/London (default: the machine's)")
	fs.StringVar(&cfg.WebDir, "web", or("CHOREBAN_WEB", ""), "directory of the Flutter web build")
	fs.StringVar(&cfg.DevCORSOrigin, "dev-cors", or("CHOREBAN_DEV_CORS", ""), "development only: let a web page served from this origin (e.g. http://localhost:5050) call the API")
	if err := fs.Parse(args); err != nil {
		return Config{}, err
	}

	cfg.Location = time.Local
	if timezone != "" {
		loc, err := time.LoadLocation(timezone)
		if err != nil {
			return Config{}, fmt.Errorf("timezone %q: %w", timezone, err)
		}
		cfg.Location = loc
	}
	return cfg, nil
}
