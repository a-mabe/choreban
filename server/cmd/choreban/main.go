// Command choreban runs the Choreban server: the JSON API under /api and
// the Flutter web build at the root path, on one address.
package main

import (
	"context"
	"errors"
	"flag"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"
	_ "time/tzdata" // so -timezone works on machines without a zoneinfo database

	"github.com/a-mabe/choreban/server"
)

func main() {
	cfg, err := server.LoadConfig(os.Args[1:], os.Getenv)
	if errors.Is(err, flag.ErrHelp) {
		return
	}
	if err != nil {
		log.Fatal(err)
	}

	srv, err := server.New(server.Options{
		DBPath:   cfg.DBPath,
		Location: cfg.Location,
		Clock:    server.SystemClock{},
		WebDir:   cfg.WebDir,
	})
	if err != nil {
		log.Fatal(err)
	}
	defer srv.Close()

	httpSrv := &http.Server{Addr: cfg.Addr, Handler: srv, ReadHeaderTimeout: 10 * time.Second}
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	go func() {
		<-ctx.Done()
		shutdown, cancel := context.WithTimeout(context.Background(), 5*time.Second)
		defer cancel()
		httpSrv.Shutdown(shutdown)
	}()

	log.Printf("choreban: listening on %s (database %s, timezone %s)", cfg.Addr, cfg.DBPath, cfg.Location)
	if err := httpSrv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
		log.Fatal(err)
	}
}
