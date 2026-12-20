package main

import (
	"bytes"
	"embed"
	"encoding/json"
	"fmt"
	"html/template"
	"io/fs"
	"log"
	"net/http"
	"net/http/httputil"
	"net/url"
	"strconv"
	"strings"
	"time"
)

//go:embed templates/*.html static/*
var embeddedFS embed.FS

type CatalogItem struct {
	ID          string  `json:"id"`
	Name        string  `json:"name"`
	Category    string  `json:"category"`
	Description string  `json:"description"`
	Price       float64 `json:"price"`
	Stock       int     `json:"stock"`
}

type ServiceHealth struct {
	Name    string
	Route   string
	Status  string
	Healthy bool
	Details string
}

type FrontendApp struct {
	catalogURL string
	ordersURL  string
	client     *http.Client
	templates  *template.Template
}

// NewFrontendApp constructs the Go + HTMX + React frontend handler.
func NewFrontendApp(catalogURL, ordersURL string) (*FrontendApp, error) {
	tmpl, err := template.ParseFS(embeddedFS, "templates/*.html")
	if err != nil {
		return nil, fmt.Errorf("parse templates: %w", err)
	}

	return &FrontendApp{
		catalogURL: strings.TrimRight(catalogURL, "/"),
		ordersURL:  strings.TrimRight(ordersURL, "/"),
		client: &http.Client{
			Timeout: 4 * time.Second,
		},
		templates: tmpl,
	}, nil
}

func (a *FrontendApp) fetchHealth(name, route, targetURL string) ServiceHealth {
	resp, err := a.client.Get(targetURL)
	if err != nil {
		return ServiceHealth{
			Name:    name,
			Route:   route,
			Status:  "DOWN",
			Healthy: false,
			Details: "unreachable",
		}
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return ServiceHealth{
			Name:    name,
			Route:   route,
			Status:  fmt.Sprintf("HTTP %d", resp.StatusCode),
			Healthy: false,
			Details: "unhealthy status",
		}
	}

	var payload map[string]any
	if err := json.NewDecoder(resp.Body).Decode(&payload); err != nil {
		return ServiceHealth{Name: name, Route: route, Status: "UP", Healthy: true, Details: "ok"}
	}

	details := fmt.Sprintf("host: %v", payload["hostname"])
	if uptime, ok := payload["uptime"]; ok {
		details = fmt.Sprintf("%s · uptime %v", details, uptime)
	}

	return ServiceHealth{
		Name:    name,
		Route:   route,
		Status:  "UP",
		Healthy: true,
		Details: details,
	}
}

func (a *FrontendApp) fetchCatalogItems(query string) ([]CatalogItem, error) {
	endpoint := a.catalogURL + "/api/catalog/items"
	if strings.TrimSpace(query) != "" {
		endpoint += "?q=" + url.QueryEscape(query)
	}

	resp, err := a.client.Get(endpoint)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("catalog service returned %d", resp.StatusCode)
	}

	var data struct {
		Items []CatalogItem `json:"items"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&data); err != nil {
		return nil, err
	}
	return data.Items, nil
}

func (a *FrontendApp) handleIndex(w http.ResponseWriter, r *http.Request) {
	if r.URL.Path != "/" {
		http.NotFound(w, r)
		return
	}
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	if err := a.templates.ExecuteTemplate(w, "index.html", map[string]string{
		"CatalogRoute": "/api/catalog/*",
		"OrdersRoute":  "/api/orders/*",
	}); err != nil {
		log.Printf("render index error: %v", err)
		http.Error(w, "template error", http.StatusInternalServerError)
	}
}

func (a *FrontendApp) handleHealthCards(w http.ResponseWriter, _ *http.Request) {
	cards := []ServiceHealth{
		a.fetchHealth("Catalog Service", "/api/catalog/*", a.catalogURL+"/api/catalog/health"),
		a.fetchHealth("Orders Service", "/api/orders/*", a.ordersURL+"/api/orders/health"),
	}
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	if err := a.templates.ExecuteTemplate(w, "health_cards", cards); err != nil {
		log.Printf("render health_cards error: %v", err)
		http.Error(w, "template error", http.StatusInternalServerError)
	}
}

func (a *FrontendApp) renderCatalogPartial(w http.ResponseWriter, query, errMsg string) {
	items, err := a.fetchCatalogItems(query)
	if err != nil && errMsg == "" {
		errMsg = "Catalog service unavailable: " + err.Error()
	}
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	if err := a.templates.ExecuteTemplate(w, "catalog_list", map[string]any{
		"Items": items,
		"Error": errMsg,
		"Query": query,
	}); err != nil {
		log.Printf("render catalog_list error: %v", err)
		http.Error(w, "template error", http.StatusInternalServerError)
	}
}

func (a *FrontendApp) handleUICatalog(w http.ResponseWriter, r *http.Request) {
	switch r.Method {
	case http.MethodGet:
		a.renderCatalogPartial(w, r.URL.Query().Get("q"), "")
	case http.MethodPost:
		if err := r.ParseForm(); err != nil {
			a.renderCatalogPartial(w, "", "Invalid form submission")
			return
		}
		price, err := strconv.ParseFloat(r.FormValue("price"), 64)
		if err != nil || price <= 0 {
			a.renderCatalogPartial(w, "", "Price must be a positive number")
			return
		}
		stock, _ := strconv.Atoi(r.FormValue("stock"))
		if stock <= 0 {
			stock = 10
		}

		payload, _ := json.Marshal(map[string]any{
			"name":        r.FormValue("name"),
			"category":    r.FormValue("category"),
			"description": r.FormValue("description"),
			"price":       price,
			"stock":       stock,
		})

		resp, err := a.client.Post(a.catalogURL+"/api/catalog/items", "application/json", bytes.NewReader(payload))
		if err != nil {
			a.renderCatalogPartial(w, "", "Failed to reach catalog service")
			return
		}
		defer resp.Body.Close()

		if resp.StatusCode != http.StatusCreated {
			a.renderCatalogPartial(w, "", fmt.Sprintf("Catalog service rejected item (HTTP %d)", resp.StatusCode))
			return
		}
		w.Header().Set("HX-Trigger", "catalogUpdated")
		a.renderCatalogPartial(w, "", "")
	default:
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
	}
}

func (a *FrontendApp) handleUICatalogDelete(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodDelete {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}
	id := strings.TrimPrefix(r.URL.Path, "/ui/catalog/")
	id = strings.Trim(id, "/")
	if id == "" {
		http.Error(w, "missing item id", http.StatusBadRequest)
		return
	}

	req, err := http.NewRequest(http.MethodDelete, a.catalogURL+"/api/catalog/items/"+url.PathEscape(id), nil)
	if err != nil {
		a.renderCatalogPartial(w, "", "Failed to build delete request")
		return
	}
	resp, err := a.client.Do(req)
	if err != nil {
		a.renderCatalogPartial(w, "", "Failed to reach catalog service")
		return
	}
	defer resp.Body.Close()

	w.Header().Set("HX-Trigger", "catalogUpdated")
	a.renderCatalogPartial(w, "", "")
}

func newPathReverseProxy(target string) (*httputil.ReverseProxy, error) {
	u, err := url.Parse(target)
	if err != nil {
		return nil, err
	}
	proxy := httputil.NewSingleHostReverseProxy(u)
	origDirector := proxy.Director
	proxy.Director = func(req *http.Request) {
		origDirector(req)
		req.Host = u.Host
	}
	proxy.ErrorHandler = func(w http.ResponseWriter, _ *http.Request, err error) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusBadGateway)
		_, _ = fmt.Fprintf(w, `{"error":"upstream service unavailable: %s"}`, err.Error())
	}
	return proxy, nil
}

// SetupRouter configures frontend, HTMX partial, static, and path-based proxy routes.
func SetupRouter(catalogURL, ordersURL string) (http.Handler, error) {
	app, err := NewFrontendApp(catalogURL, ordersURL)
	if err != nil {
		return nil, err
	}

	catalogProxy, err := newPathReverseProxy(app.catalogURL)
	if err != nil {
		return nil, err
	}
	ordersProxy, err := newPathReverseProxy(app.ordersURL)
	if err != nil {
		return nil, err
	}

	staticSub, err := fs.Sub(embeddedFS, "static")
	if err != nil {
		return nil, err
	}

	mux := http.NewServeMux()
	mux.HandleFunc("/", app.handleIndex)
	mux.HandleFunc("/health", func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write([]byte(`{"service":"frontend-service","status":"UP"}`))
	})

	// HTMX server-rendered partial endpoints
	mux.HandleFunc("/ui/health-cards", app.handleHealthCards)
	mux.HandleFunc("/ui/catalog", app.handleUICatalog)
	mux.HandleFunc("/ui/catalog/", app.handleUICatalogDelete)

	// Path-based routing to Go microservices (works standalone or behind Nginx/ALB)
	mux.Handle("/api/catalog/", catalogProxy)
	mux.Handle("/api/orders", ordersProxy)
	mux.Handle("/api/orders/", ordersProxy)

	// Embedded static CSS & React bundle
	mux.Handle("/static/", http.StripPrefix("/static/", http.FileServer(http.FS(staticSub))))

	return mux, nil
}

// NewServer creates the frontend HTTP server.
func NewServer(port, catalogURL, ordersURL string) (*http.Server, error) {
	handler, err := SetupRouter(catalogURL, ordersURL)
	if err != nil {
		return nil, err
	}
	return &http.Server{
		Addr:              ":" + port,
		Handler:           handler,
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       10 * time.Second,
		WriteTimeout:      15 * time.Second,
	}, nil
}
