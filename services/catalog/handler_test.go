package main

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestCatalogHealth(t *testing.T) {
	store := NewCatalogStore()
	router := SetupRouter(store)

	for _, path := range []string{"/health", "/api/catalog/health"} {
		req := httptest.NewRequest(http.MethodGet, path, nil)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)

		if rec.Code != http.StatusOK {
			t.Fatalf("expected 200 on %s, got %d", path, rec.Code)
		}

		var body healthResponse
		if err := json.NewDecoder(rec.Body).Decode(&body); err != nil {
			t.Fatalf("failed to decode health response: %v", err)
		}
		if body.Status != "UP" || body.Service != "catalog-service" {
			t.Fatalf("unexpected health payload: %+v", body)
		}
		if body.ItemCount != 4 {
			t.Fatalf("expected 4 seeded items, got %d", body.ItemCount)
		}
	}
}

func TestCatalogCRUDAndFiltering(t *testing.T) {
	store := NewCatalogStore()
	router := SetupRouter(store)

	// Filter by query
	req := httptest.NewRequest(http.MethodGet, "/api/catalog/items?q=aurora", nil)
	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200, got %d", rec.Code)
	}
	var listRes struct {
		Items []CatalogItem `json:"items"`
		Total int           `json:"total"`
	}
	if err := json.NewDecoder(rec.Body).Decode(&listRes); err != nil {
		t.Fatalf("decode error: %v", err)
	}
	if listRes.Total != 1 || listRes.Items[0].ID != "cat-2" {
		t.Fatalf("expected 1 Aurora item, got %+v", listRes)
	}

	// Create invalid item
	badReq := httptest.NewRequest(http.MethodPost, "/api/catalog/items", bytes.NewBufferString(`{"name":"","price":10}`))
	badRec := httptest.NewRecorder()
	router.ServeHTTP(badRec, badReq)
	if badRec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for empty name, got %d", badRec.Code)
	}

	// Create valid item
	createPayload := `{"name":"EKS Control Plane","category":"Compute","description":"Managed K8s","price":73.0,"stock":5}`
	createReq := httptest.NewRequest(http.MethodPost, "/api/catalog/items", bytes.NewBufferString(createPayload))
	createRec := httptest.NewRecorder()
	router.ServeHTTP(createRec, createReq)
	if createRec.Code != http.StatusCreated {
		t.Fatalf("expected 201, got %d: %s", createRec.Code, createRec.Body.String())
	}

	var created CatalogItem
	if err := json.NewDecoder(createRec.Body).Decode(&created); err != nil {
		t.Fatalf("decode created error: %v", err)
	}
	if created.ID != "cat-5" || created.Name != "EKS Control Plane" {
		t.Fatalf("unexpected created item: %+v", created)
	}

	// Get created item
	getReq := httptest.NewRequest(http.MethodGet, "/api/catalog/items/"+created.ID, nil)
	getRec := httptest.NewRecorder()
	router.ServeHTTP(getRec, getReq)
	if getRec.Code != http.StatusOK {
		t.Fatalf("expected 200 on get, got %d", getRec.Code)
	}

	// Delete created item
	delReq := httptest.NewRequest(http.MethodDelete, "/api/catalog/items/"+created.ID, nil)
	delRec := httptest.NewRecorder()
	router.ServeHTTP(delRec, delReq)
	if delRec.Code != http.StatusOK {
		t.Fatalf("expected 200 on delete, got %d", delRec.Code)
	}

	// Verify 404 after delete
	getAfterDel := httptest.NewRequest(http.MethodGet, "/api/catalog/items/"+created.ID, nil)
	getAfterDelRec := httptest.NewRecorder()
	router.ServeHTTP(getAfterDelRec, getAfterDel)
	if getAfterDelRec.Code != http.StatusNotFound {
		t.Fatalf("expected 404 after delete, got %d", getAfterDelRec.Code)
	}
}

func TestBuildPostgresDSNFromEnv(t *testing.T) {
	t.Setenv("DB_HOST", "db.internal")
	t.Setenv("DB_PORT", "5432")
	t.Setenv("DB_NAME", "microservices")
	t.Setenv("DB_SECRET_JSON", `{"username":"appadmin","password":"secret"}`)

	dsn, ok := buildPostgresDSNFromEnv()
	if !ok {
		t.Fatalf("expected DSN to be built")
	}
	if dsn != "postgres://appadmin:secret@db.internal:5432/microservices?sslmode=require" {
		t.Fatalf("unexpected DSN: %s", dsn)
	}
}
