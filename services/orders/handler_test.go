package main

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestOrdersHealthAndStats(t *testing.T) {
	store := NewOrderStore()
	router := SetupRouter(store)

	for _, path := range []string{"/health", "/api/orders/health"} {
		req := httptest.NewRequest(http.MethodGet, path, nil)
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)

		if rec.Code != http.StatusOK {
			t.Fatalf("expected 200 on %s, got %d", path, rec.Code)
		}
		var body healthResponse
		if err := json.NewDecoder(rec.Body).Decode(&body); err != nil {
			t.Fatalf("decode error: %v", err)
		}
		if body.Status != "UP" || body.Service != "orders-service" || body.OrderCount != 2 {
			t.Fatalf("unexpected health response: %+v", body)
		}
	}

	statsReq := httptest.NewRequest(http.MethodGet, "/api/orders/stats", nil)
	statsRec := httptest.NewRecorder()
	router.ServeHTTP(statsRec, statsReq)
	if statsRec.Code != http.StatusOK {
		t.Fatalf("expected 200 on stats, got %d", statsRec.Code)
	}
}

func TestOrdersCreateAndStatusUpdate(t *testing.T) {
	store := NewOrderStore()
	router := SetupRouter(store)

	// Invalid order (empty items)
	badReq := httptest.NewRequest(http.MethodPost, "/api/orders", bytes.NewBufferString(`{"customer":"Alice","items":[]}`))
	badRec := httptest.NewRecorder()
	router.ServeHTTP(badRec, badReq)
	if badRec.Code != http.StatusBadRequest {
		t.Fatalf("expected 400, got %d", badRec.Code)
	}

	// Valid order
	payload := `{"customer":"DevOps Guild","items":[{"itemId":"cat-4","name":"ElastiCache Redis Node","price":39.0,"quantity":2}]}`
	createReq := httptest.NewRequest(http.MethodPost, "/api/orders", bytes.NewBufferString(payload))
	createRec := httptest.NewRecorder()
	router.ServeHTTP(createRec, createReq)
	if createRec.Code != http.StatusCreated {
		t.Fatalf("expected 201, got %d: %s", createRec.Code, createRec.Body.String())
	}

	var created Order
	if err := json.NewDecoder(createRec.Body).Decode(&created); err != nil {
		t.Fatalf("decode error: %v", err)
	}
	if created.ID != "ord-1003" || created.Total != 78.0 || created.Status != "CONFIRMED" {
		t.Fatalf("unexpected created order: %+v", created)
	}

	// Update status
	patchReq := httptest.NewRequest(http.MethodPatch, "/api/orders/"+created.ID+"/status", bytes.NewBufferString(`{"status":"COMPLETED"}`))
	patchRec := httptest.NewRecorder()
	router.ServeHTTP(patchRec, patchReq)
	if patchRec.Code != http.StatusOK {
		t.Fatalf("expected 200 on status patch, got %d", patchRec.Code)
	}

	var updated Order
	if err := json.NewDecoder(patchRec.Body).Decode(&updated); err != nil {
		t.Fatalf("decode error: %v", err)
	}
	if updated.Status != "COMPLETED" {
		t.Fatalf("expected COMPLETED status, got %s", updated.Status)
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
