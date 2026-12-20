package main

import (
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"log"
	"net/url"
	"os"
	"time"

	_ "github.com/lib/pq"
)

// OrderRepository defines persistence operations for orders.
type OrderRepository interface {
	List() []Order
	Create(req createOrderRequest) Order
	UpdateStatus(id, status string) (Order, bool)
	Stats() OrderStats
	StorageType() string
	Ping(ctx context.Context) error
	StartedAt() time.Time
	Close() error
}

type rdsSecret struct {
	Username string `json:"username"`
	Password string `json:"password"`
}

// buildPostgresDSNFromEnv constructs a PostgreSQL connection string from DATABASE_URL
// or DB_HOST/DB_PORT/DB_NAME + DB_SECRET_JSON (RDS Secrets Manager) / DB_USER & DB_PASSWORD.
func buildPostgresDSNFromEnv() (string, bool) {
	if raw := os.Getenv("DATABASE_URL"); raw != "" {
		return raw, true
	}
	host := os.Getenv("DB_HOST")
	if host == "" {
		return "", false
	}

	port := os.Getenv("DB_PORT")
	if port == "" {
		port = "5432"
	}
	dbName := os.Getenv("DB_NAME")
	if dbName == "" {
		dbName = "microservices"
	}

	user := os.Getenv("DB_USER")
	pass := os.Getenv("DB_PASSWORD")
	if secretJSON := os.Getenv("DB_SECRET_JSON"); secretJSON != "" {
		var sec rdsSecret
		if err := json.Unmarshal([]byte(secretJSON), &sec); err == nil {
			if sec.Username != "" {
				user = sec.Username
			}
			if sec.Password != "" {
				pass = sec.Password
			}
		}
	}
	if user == "" {
		user = "appadmin"
	}

	sslMode := os.Getenv("DB_SSLMODE")
	if sslMode == "" {
		sslMode = "require"
	}

	u := &url.URL{
		Scheme:   "postgres",
		User:     url.UserPassword(user, pass),
		Host:     fmt.Sprintf("%s:%s", host, port),
		Path:     dbName,
		RawQuery: "sslmode=" + url.QueryEscape(sslMode),
	}
	return u.String(), true
}

// NewOrderRepositoryFromEnv connects to PostgreSQL when DB_HOST or DATABASE_URL is set,
// otherwise falls back to the in-memory store for local development and unit tests.
func NewOrderRepositoryFromEnv() (OrderRepository, error) {
	dsn, ok := buildPostgresDSNFromEnv()
	if !ok {
		log.Println("DB_HOST/DATABASE_URL not set; using in-memory orders store")
		return NewOrderStore(), nil
	}
	return NewPostgresOrderStore(dsn)
}

// PostgresOrderStore implements OrderRepository backed by PostgreSQL.
type PostgresOrderStore struct {
	db        *sql.DB
	startedAt time.Time
}

// NewPostgresOrderStore opens a PostgreSQL connection pool, ensures schema, and seeds defaults.
func NewPostgresOrderStore(dsn string) (*PostgresOrderStore, error) {
	db, err := sql.Open("postgres", dsn)
	if err != nil {
		return nil, fmt.Errorf("open postgres: %w", err)
	}
	db.SetMaxOpenConns(10)
	db.SetMaxIdleConns(5)
	db.SetConnMaxLifetime(5 * time.Minute)

	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	if err := db.PingContext(ctx); err != nil {
		_ = db.Close()
		return nil, fmt.Errorf("ping postgres: %w", err)
	}

	store := &PostgresOrderStore{db: db, startedAt: time.Now().UTC()}
	if err := store.initSchema(ctx); err != nil {
		_ = db.Close()
		return nil, err
	}
	return store, nil
}

func (s *PostgresOrderStore) initSchema(ctx context.Context) error {
	const ddl = `
CREATE SCHEMA IF NOT EXISTS orders;
CREATE TABLE IF NOT EXISTS orders.orders (
	id TEXT PRIMARY KEY,
	customer TEXT NOT NULL,
	items_json JSONB NOT NULL,
	total DOUBLE PRECISION NOT NULL,
	status TEXT NOT NULL,
	created_at TEXT NOT NULL
);`
	if _, err := s.db.ExecContext(ctx, ddl); err != nil {
		return fmt.Errorf("create orders.orders table: %w", err)
	}

	var count int
	if err := s.db.QueryRowContext(ctx, `SELECT COUNT(*) FROM orders.orders`).Scan(&count); err != nil {
		return fmt.Errorf("count orders.orders: %w", err)
	}
	if count == 0 {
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
		for _, o := range seed {
			itemsJSON, _ := json.Marshal(o.Items)
			if _, err := s.db.ExecContext(ctx,
				`INSERT INTO orders.orders (id, customer, items_json, total, status, created_at) VALUES ($1,$2,$3,$4,$5,$6)`,
				o.ID, o.Customer, string(itemsJSON), o.Total, o.Status, o.CreatedAt,
			); err != nil {
				return fmt.Errorf("seed order %s: %w", o.ID, err)
			}
		}
	}
	return nil
}

func (s *PostgresOrderStore) List() []Order {
	rows, err := s.db.Query(`SELECT id, customer, items_json, total, status, created_at FROM orders.orders ORDER BY id DESC`)
	if err != nil {
		log.Printf("postgres list orders error: %v", err)
		return []Order{}
	}
	defer rows.Close()

	var out []Order
	for rows.Next() {
		var o Order
		var rawItems []byte
		if err := rows.Scan(&o.ID, &o.Customer, &rawItems, &o.Total, &o.Status, &o.CreatedAt); err == nil {
			_ = json.Unmarshal(rawItems, &o.Items)
			out = append(out, o)
		}
	}
	return out
}

func (s *PostgresOrderStore) Create(req createOrderRequest) Order {
	id := fmt.Sprintf("ord-%d", time.Now().UnixNano())
	var total float64
	for _, it := range req.Items {
		total += it.Price * float64(it.Quantity)
	}
	total = roundCurrency(total)
	createdAt := time.Now().UTC().Format(time.RFC3339)
	itemsJSON, _ := json.Marshal(req.Items)

	_, err := s.db.Exec(
		`INSERT INTO orders.orders (id, customer, items_json, total, status, created_at) VALUES ($1,$2,$3,$4,$5,$6)`,
		id, req.Customer, string(itemsJSON), total, "CONFIRMED", createdAt,
	)
	if err != nil {
		log.Printf("postgres create order error: %v", err)
	}

	return Order{
		ID:        id,
		Customer:  req.Customer,
		Items:     req.Items,
		Total:     total,
		Status:    "CONFIRMED",
		CreatedAt: createdAt,
	}
}

func (s *PostgresOrderStore) UpdateStatus(id, status string) (Order, bool) {
	var o Order
	var rawItems []byte
	err := s.db.QueryRow(
		`UPDATE orders.orders SET status = $1 WHERE id = $2 RETURNING id, customer, items_json, total, status, created_at`,
		status, id,
	).Scan(&o.ID, &o.Customer, &rawItems, &o.Total, &o.Status, &o.CreatedAt)
	if err != nil {
		return Order{}, false
	}
	_ = json.Unmarshal(rawItems, &o.Items)
	return o, true
}

func (s *PostgresOrderStore) Stats() OrderStats {
	byStatus := map[string]int{
		"CONFIRMED":  0,
		"PROCESSING": 0,
		"COMPLETED":  0,
		"CANCELLED":  0,
	}
	rows, err := s.db.Query(`SELECT status, COUNT(*), COALESCE(SUM(total), 0) FROM orders.orders GROUP BY status`)
	if err != nil {
		return OrderStats{ByStatus: byStatus}
	}
	defer rows.Close()

	var totalOrders int
	var totalRev float64
	for rows.Next() {
		var st string
		var cnt int
		var sum float64
		if err := rows.Scan(&st, &cnt, &sum); err == nil {
			byStatus[st] = cnt
			totalOrders += cnt
			if st != "CANCELLED" {
				totalRev += sum
			}
		}
	}
	return OrderStats{
		TotalOrders:  totalOrders,
		TotalRevenue: roundCurrency(totalRev),
		ByStatus:     byStatus,
	}
}

func (s *PostgresOrderStore) StorageType() string         { return "postgres" }
func (s *PostgresOrderStore) Ping(ctx context.Context) error { return s.db.PingContext(ctx) }
func (s *PostgresOrderStore) StartedAt() time.Time        { return s.startedAt }
func (s *PostgresOrderStore) Close() error                { return s.db.Close() }
