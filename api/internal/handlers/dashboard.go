package handlers

import (
	"net/http"
	"os"
	"path/filepath"
	"strings"

	"github.com/gin-gonic/gin"
)

// ServeDashboard serves the built dashboard from dir on every path the API does not
// handle. Paths that are not a file fall back to index.html so the SPA loads.
func ServeDashboard(r *gin.Engine, dir string) {
	index := filepath.Join(dir, "index.html")
	r.NoRoute(func(c *gin.Context) {
		path := c.Request.URL.Path
		if path == "/api" || strings.HasPrefix(path, "/api/") {
			errorJSON(c, http.StatusNotFound, "not found")
			return
		}
		// Cleaning a rooted path drops any "..", so the file stays inside dir.
		file := filepath.Join(dir, filepath.Clean("/"+path))
		if info, err := os.Stat(file); err == nil && !info.IsDir() {
			c.File(file)
			return
		}
		c.File(index)
	})
}
