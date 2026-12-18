package handlers

import (
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/gin-gonic/gin"
)

func TestServeDashboard(t *testing.T) {
	gin.SetMode(gin.TestMode)
	dir := t.TempDir()
	if err := os.MkdirAll(filepath.Join(dir, "assets"), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dir, "index.html"), []byte("<html>index</html>"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dir, "assets", "app.js"), []byte("console.log(1)"), 0o644); err != nil {
		t.Fatal(err)
	}

	r := gin.New()
	r.GET("/api/ping", func(c *gin.Context) { c.String(http.StatusOK, "pong") })
	ServeDashboard(r, dir)

	tests := []struct {
		path   string
		status int
		body   string
	}{
		{"/api/ping", http.StatusOK, "pong"},
		{"/", http.StatusOK, "index"},
		{"/assets/app.js", http.StatusOK, "console.log(1)"},
		{"/some/client/route", http.StatusOK, "index"},
		{"/assets", http.StatusOK, "index"},
		{"/api/missing", http.StatusNotFound, "not found"},
	}
	for _, tt := range tests {
		w := httptest.NewRecorder()
		r.ServeHTTP(w, httptest.NewRequest(http.MethodGet, tt.path, nil))
		if w.Code != tt.status || !strings.Contains(w.Body.String(), tt.body) {
			t.Errorf("GET %s = %d %q, want %d containing %q", tt.path, w.Code, w.Body.String(), tt.status, tt.body)
		}
	}
}
