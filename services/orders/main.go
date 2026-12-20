package main

import (
	"log"
	"net/http"
	"os"
)

func main() {
	port := os.Getenv("PORT")
	if port == "" {
		port = "8082"
	}

	store, err := NewOrderRepositoryFromEnv()
	if err != nil {
		log.Fatalf("orders store initialization failed: %v", err)
	}
	defer func() { _ = store.Close() }()

	srv := NewServer(port, store)
	log.Printf("Orders microservice listening on :%s (storage=%s)", port, store.StorageType())
	if err := srv.ListenAndServe(); err != nil && err != http.ErrServerClosed {
		log.Fatalf("orders service failed: %v", err)
	}
}
