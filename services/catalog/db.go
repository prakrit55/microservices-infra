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

// CatalogRepository defines persistence operations for catalog items.
type CatalogRepository interface {
	List(query, category string) []CatalogItem
	Get(id string) (CatalogItem, bool)
	Create(req createItemRequest) CatalogItem
	Delete(id string) bool
	Count() int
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

// NewCatalogRepositoryFromEnv connects to PostgreSQL when DB_HOST or DATABASE_URL is set,
// otherwise falls back to the in-memory store for local development and unit tests.
func NewCatalogRepositoryFromEnv() (CatalogRepository, error) {
	dsn, ok := buildPostgresDSNFromEnv()
	if !ok {
		log.Println("DB_HOST/DATABASE_URL not set; using in-memory catalog store")
		return NewCatalogStore(), nil
	}
	return NewPostgresCatalogStore(dsn)
}

// PostgresCatalogStore implements CatalogRepository backed by PostgreSQL.
type PostgresCatalogStore struct {
	db        *sql.DB
	startedAt time.Time
}

// NewPostgresCatalogStore opens a PostgreSQL connection pool, ensures schema, and seeds defaults.
func NewPostgresCatalogStore(dsn string) (*PostgresCatalogStore, error) {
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

	store := &PostgresCatalogStore{db: db, startedAt: time.Now().UTC()}
	if err := store.initSchema(ctx); err != nil {
		_ = db.Close()
		return nil, err
	}
	return store, nil
}

func (s *PostgresCatalogStore) initSchema(ctx context.Context) error {
	const ddl = `
CREATE SCHEMA IF NOT EXISTS catalog;
CREATE TABLE IF NOT EXISTS catalog.catalog_items (
	id TEXT PRIMARY KEY,
	name TEXT NOT NULL,
	category TEXT NOT NULL,
	description TEXT NOT NULL DEFAULT '',
	price DOUBLE PRECISION NOT NULL,
	stock INTEGER NOT NULL DEFAULT 10,
	created_at TEXT NOT NULL
);`
	if _, err := s.db.ExecContext(ctx, ddl); err != nil {
		return fmt.Errorf("create catalog.catalog_items table: %w", err)
	}

	var count int
	if err := s.db.QueryRowContext(ctx, `SELECT COUNT(*) FROM catalog.catalog_items`).Scan(&count); err != nil {
		return fmt.Errorf("count catalog.catalog_items: %w", err)
	}
	if count == 0 {
		now := time.Now().UTC().Format(time.RFC3339)
		seed := []CatalogItem{
			{ID: "cat-1", Name: "Fargate Compute Unit", Category: "Compute", Description: "Serverless container runtime (2 vCPU, 4GB RAM)", Price: 49.99, Stock: 25, CreatedAt: now},
			{ID: "cat-2", Name: "Managed Aurora Postgres", Category: "Database", Description: "Multi-AZ serverless relational database", Price: 129.00, Stock: 12, CreatedAt: now},
			{ID: "cat-3", Name: "Application Load Balancer", Category: "Networking", Description: "L7 path-based routing with TLS termination", Price: 24.50, Stock: 40, CreatedAt: now},
			{ID: "cat-4", Name: "ElastiCache Redis Node", Category: "Cache", Description: "Low-latency in-memory data store", Price: 39.00, Stock: 18, CreatedAt: now},
		}
		for _, it := range seed {
			if _, err := s.db.ExecContext(ctx,
				`INSERT INTO catalog.catalog_items (id, name, category, description, price, stock, created_at) VALUES ($1,$2,$3,$4,$5,$6,$7)`,
				it.ID, it.Name, it.Category, it.Description, it.Price, it.Stock, it.CreatedAt,
			); err != nil {
				return fmt.Errorf("seed catalog item %s: %w", it.ID, err)
			}
		}
	}
	return nil
}

func (s *PostgresCatalogStore) List(query, category string) []CatalogItem {
	sqlQuery := `SELECT id, name, category, description, price, stock, created_at FROM catalog.catalog_items WHERE 1=1`
	var args []any
	idx := 1
	if category != "" {
		sqlQuery += fmt.Sprintf(" AND LOWER(category) = LOWER($%d)", idx)
		args = append(args, category)
		idx++
	}
	if query != "" {
		sqlQuery += fmt.Sprintf(" AND (LOWER(name) LIKE LOWER($%d) OR LOWER(category) LIKE LOWER($%d) OR LOWER(description) LIKE LOWER($%d))", idx, idx, idx)
		args = append(args, "%"+query+"%")
	}
	sqlQuery += " ORDER BY id ASC"

	rows, err := s.db.Query(sqlQuery, args...)
	if err != nil {
		log.Printf("postgres list catalog error: %v", err)
		return []CatalogItem{}
	}
	defer rows.Close()

	var items []CatalogItem
	for rows.Next() {
		var it CatalogItem
		if err := rows.Scan(&it.ID, &it.Name, &it.Category, &it.Description, &it.Price, &it.Stock, &it.CreatedAt); err == nil {
			items = append(items, it)
		}
	}
	return items
}

func (s *PostgresCatalogStore) Get(id string) (CatalogItem, bool) {
	var it CatalogItem
	err := s.db.QueryRow(
		`SELECT id, name, category, description, price, stock, created_at FROM catalog.catalog_items WHERE id = $1`, id,
	).Scan(&it.ID, &it.Name, &it.Category, &it.Description, &it.Price, &it.Stock, &it.CreatedAt)
	if err != nil {
		return CatalogItem{}, false
	}
	return it, true
}

func (s *PostgresCatalogStore) Create(req createItemRequest) CatalogItem {
	id := fmt.Sprintf("cat-%d", time.Now().UnixNano())
	createdAt := time.Now().UTC().Format(time.RFC3339)
	_, err := s.db.Exec(
		`INSERT INTO catalog.catalog_items (id, name, category, description, price, stock, created_at) VALUES ($1,$2,$3,$4,$5,$6,$7)`,
		id, req.Name, req.Category, req.Description, req.Price, req.Stock, createdAt,
	)
	if err != nil {
		log.Printf("postgres create catalog item error: %v", err)
	}
	return CatalogItem{
		ID:          id,
		Name:        req.Name,
		Category:    req.Category,
		Description: req.Description,
		Price:       req.Price,
		Stock:       req.Stock,
		CreatedAt:   createdAt,
	}
}

func (s *PostgresCatalogStore) Delete(id string) bool {
	res, err := s.db.Exec(`DELETE FROM catalog.catalog_items WHERE id = $1`, id)
	if err != nil {
		return false
	}
	n, _ := res.RowsAffected()
	return n > 0
}

func (s *PostgresCatalogStore) Count() int {
	var c int
	_ = s.db.QueryRow(`SELECT COUNT(*) FROM catalog.catalog_items`).Scan(&c)
	return c
}

func (s *PostgresCatalogStore) StorageType() string         { return "postgres" }
func (s *PostgresCatalogStore) Ping(ctx context.Context) error { return s.db.PingContext(ctx) }
func (s *PostgresCatalogStore) StartedAt() time.Time        { return s.startedAt }
func (s *PostgresCatalogStore) Close() error                { return s.db.Close() }
