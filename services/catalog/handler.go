package main

import (
	"context"
	"encoding/json"
	"fmt"
	"log"
	"net/http"
	"os"
	"sort"
	"strings"
	"sync"
	"time"
)

// CatalogItem represents a product or cloud service in the catalog.
type CatalogItem struct {
	ID          string  `json:"id"`
	Name        string  `json:"name"`
	Category    string  `json:"category"`
	Description string  `json:"description"`
	Price       float64 `json:"price"`
	Stock       int     `json:"stock"`
	CreatedAt   string  `json:"createdAt"`
}

type createItemRequest struct {
	Name        string  `json:"name"`
	Category    string  `json:"category"`
	Description string  `json:"description"`
	Price       float64 `json:"price"`
	Stock       int     `json:"stock"`
}

type healthResponse struct {
	Service   string `json:"service"`
	Status    string `json:"status"`
	Storage   string `json:"storage"`
	Hostname  string `json:"hostname"`
	ItemCount int    `json:"itemCount"`
	Uptime    string `json:"uptime"`
}

// CatalogStore is a thread-safe in-memory store for catalog items.
type CatalogStore struct {
	mu        sync.RWMutex
	items     map[string]CatalogItem
	nextID    int
	startedAt time.Time
}

// NewCatalogStore initializes the store with default seeded items.
func NewCatalogStore() *CatalogStore {
	now := time.Now().UTC().Format(time.RFC3339)
	seed := []CatalogItem{
		{ID: "cat-1", Name: "Fargate Compute Unit", Category: "Compute", Description: "Serverless container runtime (2 vCPU, 4GB RAM)", Price: 49.99, Stock: 25, CreatedAt: now},
		{ID: "cat-2", Name: "Managed Aurora Postgres", Category: "Database", Description: "Multi-AZ serverless relational database", Price: 129.00, Stock: 12, CreatedAt: now},
		{ID: "cat-3", Name: "Application Load Balancer", Category: "Networking", Description: "L7 path-based routing with TLS termination", Price: 24.50, Stock: 40, CreatedAt: now},
		{ID: "cat-4", Name: "ElastiCache Redis Node", Category: "Cache", Description: "Low-latency in-memory data store", Price: 39.00, Stock: 18, CreatedAt: now},
	}

	m := make(map[string]CatalogItem, len(seed))
	for _, item := range seed {
		m[item.ID] = item
	}

	return &CatalogStore{
		items:     m,
		nextID:    len(seed) + 1,
		startedAt: time.Now().UTC(),
	}
}

func (s *CatalogStore) List(query, category string) []CatalogItem {
	s.mu.RLock()
	defer s.mu.RUnlock()

	q := strings.ToLower(strings.TrimSpace(query))
	cat := strings.ToLower(strings.TrimSpace(category))

	out := make([]CatalogItem, 0, len(s.items))
	for _, item := range s.items {
		if cat != "" && strings.ToLower(item.Category) != cat {
			continue
		}
		if q != "" {
			haystack := strings.ToLower(item.Name + " " + item.Category + " " + item.Description)
			if !strings.Contains(haystack, q) {
				continue
			}
		}
		out = append(out, item)
	}

	sort.Slice(out, func(i, j int) bool {
		return out[i].ID < out[j].ID
	})
	return out
}

func (s *CatalogStore) Get(id string) (CatalogItem, bool) {
	s.mu.RLock()
	defer s.mu.RUnlock()
	item, ok := s.items[id]
	return item, ok
}

func (s *CatalogStore) Create(req createItemRequest) CatalogItem {
	s.mu.Lock()
	defer s.mu.Unlock()

	id := fmt.Sprintf("cat-%d", s.nextID)
	s.nextID++

	item := CatalogItem{
		ID:          id,
		Name:        strings.TrimSpace(req.Name),
		Category:    strings.TrimSpace(req.Category),
		Description: strings.TrimSpace(req.Description),
		Price:       req.Price,
		Stock:       req.Stock,
		CreatedAt:   time.Now().UTC().Format(time.RFC3339),
	}
	s.items[id] = item
	return item
}

func (s *CatalogStore) Delete(id string) bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	if _, ok := s.items[id]; !ok {
		return false
	}
	delete(s.items, id)
	return true
}

func (s *CatalogStore) Count() int {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return len(s.items)
}

func (s *CatalogStore) StorageType() string            { return "memory" }
func (s *CatalogStore) Ping(_ context.Context) error   { return nil }
func (s *CatalogStore) StartedAt() time.Time           { return s.startedAt }
func (s *CatalogStore) Close() error                   { return nil }

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	if err := json.NewEncoder(w).Encode(payload); err != nil {
		log.Printf("json encode error: %v", err)
	}
}

func writeError(w http.ResponseWriter, status int, msg string) {
	writeJSON(w, status, map[string]string{"error": msg})
}

// SetupRouter configures path-based routes for the catalog microservice.
func SetupRouter(store CatalogRepository) http.Handler {
	mux := http.NewServeMux()

	healthHandler := func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodGet {
			writeError(w, http.StatusMethodNotAllowed, "method not allowed")
			return
		}
		if err := store.Ping(r.Context()); err != nil {
			writeError(w, http.StatusServiceUnavailable, "database unhealthy")
			return
		}
		host, err := os.Hostname()
		if err != nil || host == "" {
			host = "catalog-local"
		}
		writeJSON(w, http.StatusOK, healthResponse{
			Service:   "catalog-service",
			Status:    "UP",
			Storage:   store.StorageType(),
			Hostname:  host,
			ItemCount: store.Count(),
			Uptime:    time.Since(store.StartedAt()).Round(time.Second).String(),
		})
	}

	itemsHandler := func(w http.ResponseWriter, r *http.Request) {
		switch r.Method {
		case http.MethodGet:
			q := r.URL.Query().Get("q")
			cat := r.URL.Query().Get("category")
			items := store.List(q, cat)
			writeJSON(w, http.StatusOK, map[string]any{
				"items": items,
				"total": len(items),
			})
		case http.MethodPost:
			var req createItemRequest
			if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
				writeError(w, http.StatusBadRequest, "invalid JSON payload")
				return
			}
			if strings.TrimSpace(req.Name) == "" {
				writeError(w, http.StatusBadRequest, "name is required")
				return
			}
			if req.Price <= 0 {
				writeError(w, http.StatusBadRequest, "price must be greater than zero")
				return
			}
			if req.Category == "" {
				req.Category = "General"
			}
			if req.Stock <= 0 {
				req.Stock = 10
			}
			item := store.Create(req)
			writeJSON(w, http.StatusCreated, item)
		default:
			writeError(w, http.StatusMethodNotAllowed, "method not allowed")
		}
	}

	itemByIDHandler := func(w http.ResponseWriter, r *http.Request) {
		id := strings.TrimPrefix(r.URL.Path, "/api/catalog/items/")
		id = strings.Trim(id, "/")
		if id == "" || strings.Contains(id, "/") {
			writeError(w, http.StatusNotFound, "item not found")
			return
		}

		switch r.Method {
		case http.MethodGet:
			item, ok := store.Get(id)
			if !ok {
				writeError(w, http.StatusNotFound, "item not found")
				return
			}
			writeJSON(w, http.StatusOK, item)
		case http.MethodDelete:
			if !store.Delete(id) {
				writeError(w, http.StatusNotFound, "item not found")
				return
			}
			writeJSON(w, http.StatusOK, map[string]string{"deleted": id})
		default:
			writeError(w, http.StatusMethodNotAllowed, "method not allowed")
		}
	}

	mux.HandleFunc("/health", healthHandler)
	mux.HandleFunc("/api/catalog/health", healthHandler)
	mux.HandleFunc("/api/catalog/items", itemsHandler)
	mux.HandleFunc("/api/catalog/items/", itemByIDHandler)

	return mux
}

// NewServer creates an HTTP server with production timeouts.
func NewServer(port string, store CatalogRepository) *http.Server {
	return &http.Server{
		Addr:              ":" + port,
		Handler:           SetupRouter(store),
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       10 * time.Second,
		WriteTimeout:      10 * time.Second,
	}
}
