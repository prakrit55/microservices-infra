package main

import (
	"context"
	"encoding/json"
	"fmt"
	"log"
	"math"
	"net/http"
	"os"
	"sort"
	"strings"
	"sync"
	"time"
)

// OrderItem represents a line item inside an order.
type OrderItem struct {
	ItemID   string  `json:"itemId"`
	Name     string  `json:"name"`
	Price    float64 `json:"price"`
	Quantity int     `json:"quantity"`
}

// Order represents a customer order processed by the orders microservice.
type Order struct {
	ID        string      `json:"id"`
	Customer  string      `json:"customer"`
	Items     []OrderItem `json:"items"`
	Total     float64     `json:"total"`
	Status    string      `json:"status"`
	CreatedAt string      `json:"createdAt"`
}

type createOrderRequest struct {
	Customer string      `json:"customer"`
	Items    []OrderItem `json:"items"`
}

type updateStatusRequest struct {
	Status string `json:"status"`
}

type OrderStats struct {
	TotalOrders  int            `json:"totalOrders"`
	TotalRevenue float64        `json:"totalRevenue"`
	ByStatus     map[string]int `json:"byStatus"`
}

type healthResponse struct {
	Service      string  `json:"service"`
	Status       string  `json:"status"`
	Storage      string  `json:"storage"`
	Hostname     string  `json:"hostname"`
	OrderCount   int     `json:"orderCount"`
	TotalRevenue float64 `json:"totalRevenue"`
	Uptime       string  `json:"uptime"`
}

var validStatuses = map[string]bool{
	"CONFIRMED":  true,
	"PROCESSING": true,
	"COMPLETED":  true,
	"CANCELLED":  true,
}

// OrderStore is a thread-safe in-memory store for orders.
type OrderStore struct {
	mu        sync.RWMutex
	orders    map[string]Order
	nextID    int
	startedAt time.Time
}

// NewOrderStore initializes the store with a couple of sample orders.
func NewOrderStore() *OrderStore {
	now := time.Now().UTC().Format(time.RFC3339)
	seed := []Order{
		{
			ID:       "ord-1001",
			Customer: "Platform Engineering",
			Items: []OrderItem{
				{ItemID: "cat-1", Name: "Fargate Compute Unit", Price: 49.99, Quantity: 2},
				{ItemID: "cat-3", Name: "Application Load Balancer", Price: 24.50, Quantity: 1},
			},
			Total:     124.48,
			Status:    "COMPLETED",
			CreatedAt: now,
		},
		{
			ID:       "ord-1002",
			Customer: "Checkout Team",
			Items: []OrderItem{
				{ItemID: "cat-2", Name: "Managed Aurora Postgres", Price: 129.00, Quantity: 1},
			},
			Total:     129.00,
			Status:    "PROCESSING",
			CreatedAt: now,
		},
	}

	m := make(map[string]Order, len(seed))
	for _, o := range seed {
		m[o.ID] = o
	}

	return &OrderStore{
		orders:    m,
		nextID:    1003,
		startedAt: time.Now().UTC(),
	}
}

func roundCurrency(v float64) float64 {
	return math.Round(v*100) / 100
}

func (s *OrderStore) List() []Order {
	s.mu.RLock()
	defer s.mu.RUnlock()

	out := make([]Order, 0, len(s.orders))
	for _, o := range s.orders {
		out = append(out, o)
	}
	sort.Slice(out, func(i, j int) bool {
		return out[i].ID > out[j].ID
	})
	return out
}

func (s *OrderStore) Create(req createOrderRequest) Order {
	s.mu.Lock()
	defer s.mu.Unlock()

	id := fmt.Sprintf("ord-%d", s.nextID)
	s.nextID++

	var total float64
	for _, it := range req.Items {
		total += it.Price * float64(it.Quantity)
	}

	order := Order{
		ID:        id,
		Customer:  strings.TrimSpace(req.Customer),
		Items:     req.Items,
		Total:     roundCurrency(total),
		Status:    "CONFIRMED",
		CreatedAt: time.Now().UTC().Format(time.RFC3339),
	}
	s.orders[id] = order
	return order
}

func (s *OrderStore) UpdateStatus(id, status string) (Order, bool) {
	s.mu.Lock()
	defer s.mu.Unlock()

	o, ok := s.orders[id]
	if !ok {
		return Order{}, false
	}
	o.Status = status
	s.orders[id] = o
	return o, true
}

func (s *OrderStore) Stats() OrderStats {
	s.mu.RLock()
	defer s.mu.RUnlock()

	byStatus := map[string]int{
		"CONFIRMED":  0,
		"PROCESSING": 0,
		"COMPLETED":  0,
		"CANCELLED":  0,
	}
	var rev float64
	for _, o := range s.orders {
		byStatus[o.Status]++
		if o.Status != "CANCELLED" {
			rev += o.Total
		}
	}

	return OrderStats{
		TotalOrders:  len(s.orders),
		TotalRevenue: roundCurrency(rev),
		ByStatus:     byStatus,
	}
}

func (s *OrderStore) StorageType() string          { return "memory" }
func (s *OrderStore) Ping(_ context.Context) error { return nil }
func (s *OrderStore) StartedAt() time.Time         { return s.startedAt }
func (s *OrderStore) Close() error                 { return nil }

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

// SetupRouter configures path-based routes for the orders microservice.
func SetupRouter(store OrderRepository) http.Handler {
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
			host = "orders-local"
		}
		stats := store.Stats()
		writeJSON(w, http.StatusOK, healthResponse{
			Service:      "orders-service",
			Status:       "UP",
			Storage:      store.StorageType(),
			Hostname:     host,
			OrderCount:   stats.TotalOrders,
			TotalRevenue: stats.TotalRevenue,
			Uptime:       time.Since(store.StartedAt()).Round(time.Second).String(),
		})
	}

	ordersHandler := func(w http.ResponseWriter, r *http.Request) {
		switch r.Method {
		case http.MethodGet:
			orders := store.List()
			writeJSON(w, http.StatusOK, map[string]any{
				"orders": orders,
				"stats":  store.Stats(),
			})
		case http.MethodPost:
			var req createOrderRequest
			if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
				writeError(w, http.StatusBadRequest, "invalid JSON payload")
				return
			}
			if strings.TrimSpace(req.Customer) == "" {
				writeError(w, http.StatusBadRequest, "customer is required")
				return
			}
			if len(req.Items) == 0 {
				writeError(w, http.StatusBadRequest, "at least one order item is required")
				return
			}
			for _, it := range req.Items {
				if it.Quantity <= 0 || it.Price < 0 || strings.TrimSpace(it.Name) == "" {
					writeError(w, http.StatusBadRequest, "each item requires name, non-negative price, and quantity > 0")
					return
				}
			}
			order := store.Create(req)
			writeJSON(w, http.StatusCreated, order)
		default:
			writeError(w, http.StatusMethodNotAllowed, "method not allowed")
		}
	}

	orderActionHandler := func(w http.ResponseWriter, r *http.Request) {
		rest := strings.TrimPrefix(r.URL.Path, "/api/orders/")
		parts := strings.Split(strings.Trim(rest, "/"), "/")
		if len(parts) != 2 || parts[1] != "status" || r.Method != http.MethodPatch {
			writeError(w, http.StatusNotFound, "route not found")
			return
		}

		var req updateStatusRequest
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			writeError(w, http.StatusBadRequest, "invalid JSON payload")
			return
		}
		status := strings.ToUpper(strings.TrimSpace(req.Status))
		if !validStatuses[status] {
			writeError(w, http.StatusBadRequest, "invalid order status")
			return
		}

		order, ok := store.UpdateStatus(parts[0], status)
		if !ok {
			writeError(w, http.StatusNotFound, "order not found")
			return
		}
		writeJSON(w, http.StatusOK, order)
	}

	statsHandler := func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodGet {
			writeError(w, http.StatusMethodNotAllowed, "method not allowed")
			return
		}
		writeJSON(w, http.StatusOK, store.Stats())
	}

	mux.HandleFunc("/health", healthHandler)
	mux.HandleFunc("/api/orders/health", healthHandler)
	mux.HandleFunc("/api/orders/stats", statsHandler)
	mux.HandleFunc("/api/orders", ordersHandler)
	mux.HandleFunc("/api/orders/", orderActionHandler)

	return mux
}

// NewServer creates an HTTP server with production timeouts.
func NewServer(port string, store OrderRepository) *http.Server {
	return &http.Server{
		Addr:              ":" + port,
		Handler:           SetupRouter(store),
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       10 * time.Second,
		WriteTimeout:      10 * time.Second,
	}
}
