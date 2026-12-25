// Package testdb makes throwaway databases for tests. They use GODSEED_TEST_DB, a server where databases may be
// created, such as postgres://postgres@127.0.0.1:54329/postgres?sslmode=disable; without it the tests are skipped.
package testdb

import (
	"database/sql"
	"fmt"
	"net/url"
	"os"
	"testing"
	"time"

	_ "github.com/lib/pq"
)

// New returns the address of an empty database that goes away with the test.
func New(t testing.TB) string {
	base := os.Getenv("GODSEED_TEST_DB")
	if base == "" {
		t.Skip("set GODSEED_TEST_DB to test against PostgreSQL")
	}
	u, err := url.Parse(base)
	if err != nil {
		t.Fatal(err)
	}
	run := func(q string) error {
		db, err := sql.Open("postgres", base)
		if err != nil {
			return err
		}
		defer db.Close()
		_, err = db.Exec(q)
		return err
	}
	name := fmt.Sprintf("t_%d", time.Now().UnixNano())
	if err := run("CREATE DATABASE " + name); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { run("DROP DATABASE IF EXISTS " + name + " WITH (FORCE)") })
	u.Path = "/" + name
	return u.String()
}
