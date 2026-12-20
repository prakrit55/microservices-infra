package main

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"testing"
)

func TestFrontendAndPathBasedRouting(t *testing.T) {
	catalogMock := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		switch r.URL.Path {
		case "/api/catalog/health":
			_, _ = w.Write([]byte(`{"service":"catalog-service","status":"UP","hostname":"mock-cat","uptime":"5s"}`))
		case "/api/catalog/items":
			if r.Method == http.MethodPost {
				w.WriteHeader(http.StatusCreated)
				_, _ = w.Write([]byte(`{"id":"cat-99","name":"Mock Service"}`))
				return
			}
			_, _ = w.Write([]byte(`{"items":[{"id":"cat-1","name":"Fargate Compute","category":"Compute","description":"Serverless","price":49.99,"stock":10}],"total":1}`))
		default:
			http.NotFound(w, r)
		}
	}))
	defer catalogMock.Close()

	ordersMock := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		switch r.URL.Path {
		case "/api/orders/health":
			_, _ = w.Write([]byte(`{"service":"orders-service","status":"UP","hostname":"mock-ord","uptime":"5s"}`))
		case "/api/orders":
			_, _ = w.Write([]byte(`{"orders":[],"stats":{"totalOrders":0,"totalRevenue":0}}`))
		default:
			http.NotFound(w, r)
		}
	}))
	defer ordersMock.Close()

	router, err := SetupRouter(catalogMock.URL, ordersMock.URL)
	if err != nil {
		t.Fatalf("SetupRouter failed: %v", err)
	}

	// 1. Index page renders Go + HTMX + React shell
	idxReq := httptest.NewRequest(http.MethodGet, "/", nil)
	idxRec := httptest.NewRecorder()
	router.ServeHTTP(idxRec, idxReq)
	if idxRec.Code != http.StatusOK {
		t.Fatalf("expected 200 on /, got %d", idxRec.Code)
	}
	if !strings.Contains(idxRec.Body.String(), "htmx.org") || !strings.Contains(idxRec.Body.String(), "react-order-app.js") {
		t.Fatalf("expected HTMX and React assets in index HTML")
	}

	// 2. HTMX health cards partial
	hcReq := httptest.NewRequest(http.MethodGet, "/ui/health-cards", nil)
	hcRec := httptest.NewRecorder()
	router.ServeHTTP(hcRec, hcReq)
	if hcRec.Code != http.StatusOK || !strings.Contains(hcRec.Body.String(), "Catalog Service") {
		t.Fatalf("expected health cards partial, got %d: %s", hcRec.Code, hcRec.Body.String())
	}

	// 3. HTMX catalog partial + POST create
	catReq := httptest.NewRequest(http.MethodGet, "/ui/catalog", nil)
	catRec := httptest.NewRecorder()
	router.ServeHTTP(catRec, catReq)
	if catRec.Code != http.StatusOK || !strings.Contains(catRec.Body.String(), "Fargate Compute") {
		t.Fatalf("expected catalog partial, got %d", catRec.Code)
	}

	form := url.Values{"name": {"Lambda"}, "category": {"Compute"}, "price": {"12.50"}, "stock": {"5"}}
	postReq := httptest.NewRequest(http.MethodPost, "/ui/catalog", strings.NewReader(form.Encode()))
	postReq.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	postRec := httptest.NewRecorder()
	router.ServeHTTP(postRec, postReq)
	if postRec.Code != http.StatusOK || postRec.Header().Get("HX-Trigger") != "catalogUpdated" {
		t.Fatalf("expected HX-Trigger catalogUpdated, got status %d", postRec.Code)
	}

	// 4. Path-based reverse proxy to /api/catalog/items and /api/orders
	proxyCatReq := httptest.NewRequest(http.MethodGet, "/api/catalog/items", nil)
	proxyCatRec := httptest.NewRecorder()
	router.ServeHTTP(proxyCatRec, proxyCatReq)
	if proxyCatRec.Code != http.StatusOK {
		t.Fatalf("expected 200 proxying /api/catalog/items, got %d", proxyCatRec.Code)
	}
	var catBody map[string]any
	if err := json.NewDecoder(proxyCatRec.Body).Decode(&catBody); err != nil {
		t.Fatalf("decode proxy catalog error: %v", err)
	}

	proxyOrdReq := httptest.NewRequest(http.MethodGet, "/api/orders", nil)
	proxyOrdRec := httptest.NewRecorder()
	router.ServeHTTP(proxyOrdRec, proxyOrdReq)
	if proxyOrdRec.Code != http.StatusOK {
		t.Fatalf("expected 200 proxying /api/orders, got %d", proxyOrdRec.Code)
	}
}
