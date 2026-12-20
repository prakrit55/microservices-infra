package main

import (
	"log"
	"net/http"
	"os"
)

func getEnv(key, fallback string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return fallback
}

func main() {
	port := getEnv("PORT", "8080")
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
