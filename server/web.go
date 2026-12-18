package server

import (
	"embed"
	"fmt"
	"io/fs"
	"net/http"
	"os"
)

//go:embed placeholder
var placeholder embed.FS

// webHandler serves the Flutter web build in dir, or a placeholder page
// when dir is empty. It is mounted at "/" behind the /api routes, so /api
// paths never reach it.
func webHandler(dir string) (http.Handler, error) {
	if dir == "" {
		sub, err := fs.Sub(placeholder, "placeholder")
		return http.FileServerFS(sub), err
	}
	if info, err := os.Stat(dir); err != nil || !info.IsDir() {
		return nil, fmt.Errorf("web build directory %q not found", dir)
	}
	return http.FileServerFS(os.DirFS(dir)), nil
}
