package main

import (
	"flag"
	"fmt"
	"log"
	"net/http"
	"os"
	"time"
)

func getEnv(key, fallback string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return fallback
}

func runHealthcheck(port string) int {
	client := &http.Client{Timeout: 3 * time.Second}
	resp, err := client.Get(fmt.Sprintf("http://127.0.0.1:%s/health", port))
	if err != nil {
		return 1
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return 1
	}
	return 0
}

func main() {
	healthcheck := flag.Bool("healthcheck", false, "run local /health check and exit")
	flag.Parse()

	port := getEnv("PORT", "8080")
	if *healthcheck {
		os.Exit(runHealthcheck(port))
	}

	apiGW := os.Getenv("API_GATEWAY_URL")
	catalogDefault := "http://localhost:8081"
	ordersDefault := "http://localhost:8082"
	if apiGW != "" {
		catalogDefault = apiGW
		ordersDefault = apiGW
	}
	catalogURL := getEnv("CATALOG_SERVICE_URL", catalogDefault)
	ordersURL := getEnv("ORDERS_SERVICE_URL", ordersDefault)

	srv, err := NewServer(port, catalogURL, ordersURL)
	if err != nil {
		log.Fatalf("failed to initialize frontend server: %v", err)
	}

	log.Printf("Frontend (Go + HTMX + React) listening on :%s (catalog=%s, orders=%s)", port, catalogURL, ordersURL)
	if err := srv.ListenAndServe(); err != nil && err != http.ErrServerClosed {
		log.Fatalf("frontend server failed: %v", err)
	}
}
