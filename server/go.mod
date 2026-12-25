module godseed/server

go 1.27

require (
	github.com/gorilla/websocket v1.5.3
	github.com/lib/pq v1.12.3
	golang.org/x/text v0.45.0
)

// The Go project's own mirror of x/text: it can be fetched where golang.org cannot. Everything used is in vendor/.
replace golang.org/x/text => github.com/golang/text v0.45.0
