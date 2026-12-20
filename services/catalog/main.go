package main

import (
	"log"
	"net/http"
	"os"
)

func main() {
	port := os.Getenv("PORT")
	if port == "" {
		port = "8081"
	}

	store, err := NewCatalogRepositoryFromEnv()
	if err != nil {
		log.Fatalf("catalog store initialization failed: %v", err)
	}
	defer func() { _ = store.Close() }()

	srv := NewServer(port, store)
	log.Printf("Catalog microservice listening on :%s (storage=%s)", port, store.StorageType())
	if err := srv.ListenAndServe(); err != nil && err != http.ErrServerClosed {
		log.Fatalf("catalog service failed: %v", err)
	}
}
