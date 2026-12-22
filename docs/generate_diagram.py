"""
AWS Architecture Diagram - Refined & Polished
Generates a high-quality PNG from scratch using matplotlib + patches
"""

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
from matplotlib.patches import FancyBboxPatch, FancyArrowPatch
import matplotlib.patheffects as pe
import numpy as np

# ── Canvas ──────────────────────────────────────────────────────────────────
fig, ax = plt.subplots(figsize=(22, 14))
ax.set_xlim(0, 22)
ax.set_ylim(0, 14)
ax.axis("off")
fig.patch.set_facecolor("#F8F9FA")
ax.set_facecolor("#F8F9FA")

# ── Colour palette ───────────────────────────────────────────────────────────
C = {
    "aws_orange":    "#FF9900",
    "aws_dark":      "#232F3E",
    "blue":          "#1A73E8",
    "blue_light":    "#E8F0FE",
    "green":         "#34A853",
    "green_light":   "#E6F4EA",
    "purple":        "#7B2FBE",
    "purple_light":  "#F3E8FF",
    "red":           "#EA4335",
    "gray":          "#5F6368",
    "gray_light":    "#F1F3F4",
    "white":         "#FFFFFF",
    "vpc_border":    "#6C757D",
    "vpc_fill":      "#FAFAFA",
    "public_fill":   "#EDF7ED",
    "private_fill":  "#EAF3FB",
    "cicd_fill":     "#FFF8E7",
    "ecs_fill":      "#FFF3E0",
    "arrow":         "#37474F",
    "dashed":        "#9E9E9E",
    "tg_blue_fill":  "#E3F2FD",
    "tg_green_fill": "#F1F8E9",
}

# ── Helper: rounded rectangle ────────────────────────────────────────────────
def rrect(ax, x, y, w, h, fc, ec, lw=1.5, alpha=1.0, radius=0.3, ls="-", zorder=2):
    p = FancyBboxPatch((x, y), w, h,
                       boxstyle=f"round,pad=0,rounding_size={radius}",
                       facecolor=fc, edgecolor=ec, linewidth=lw,
                       alpha=alpha, zorder=zorder, linestyle=ls)
    ax.add_patch(p)
    return p

def shadow_rect(ax, x, y, w, h, fc, ec, lw=1.5, radius=0.3, zorder=2):
    # shadow
    ax.add_patch(FancyBboxPatch((x+0.06, y-0.06), w, h,
                                boxstyle=f"round,pad=0,rounding_size={radius}",
                                facecolor="#CCCCCC", edgecolor="none",
                                alpha=0.4, zorder=zorder-1))
    rrect(ax, x, y, w, h, fc, ec, lw=lw, radius=radius, zorder=zorder)

# ── Helper: section header label ─────────────────────────────────────────────
def section_label(ax, x, y, text, fc, ec, fontsize=9, zorder=5):
    ax.text(x, y, text, fontsize=fontsize, fontweight="bold",
            color=ec, va="center", ha="left",
            bbox=dict(boxstyle="round,pad=0.25", facecolor=fc, edgecolor=ec, linewidth=1.2),
            zorder=zorder)

# ── Helper: service box (icon placeholder + label) ───────────────────────────
def service_box(ax, cx, cy, label1, label2, icon_color, text_color="#232F3E",
                w=1.6, h=1.0, zorder=4, fontsize=7.5):
    x, y = cx - w/2, cy - h/2
    shadow_rect(ax, x, y, w, h, fc=C["white"], ec=icon_color, lw=2, radius=0.22, zorder=zorder)
    # Coloured icon square at top
    icon_h = 0.28
    ax.add_patch(FancyBboxPatch((x, y+h-icon_h), w, icon_h,
                                boxstyle="round,pad=0,rounding_size=0.1",
                                facecolor=icon_color, edgecolor="none", zorder=zorder+1))
    # Icon initials
    initials = "".join(w[0].upper() for w in label1.split() if w)[:3]
    ax.text(cx, cy + h/2 - icon_h/2, initials,
            fontsize=6.5, fontweight="bold", color="white",
            ha="center", va="center", zorder=zorder+2)
    # Labels
    ax.text(cx, cy + 0.07, label1, fontsize=fontsize, fontweight="bold",
            color=text_color, ha="center", va="center", zorder=zorder+1)
    if label2:
        ax.text(cx, cy - 0.22, label2, fontsize=6.2, color=C["gray"],
                ha="center", va="center", zorder=zorder+1)

# ── Helper: target group pill ────────────────────────────────────────────────
def tg_pill(ax, cx, cy, label1, label2, is_green=False, zorder=4):
    fc = C["tg_green_fill"] if is_green else C["tg_blue_fill"]
    ec = C["green"] if is_green else C["blue"]
    w, h = 1.35, 0.52
    x, y = cx - w/2, cy - h/2
    rrect(ax, x, y, w, h, fc=fc, ec=ec, lw=1.5, radius=0.14, zorder=zorder)
    ax.text(cx, cy + 0.07, label1, fontsize=7, fontweight="bold",
            color=ec, ha="center", va="center", zorder=zorder+1)
    ax.text(cx, cy - 0.14, label2, fontsize=6.2, color=C["gray"],
            ha="center", va="center", zorder=zorder+1)

# ── Helper: arrow ─────────────────────────────────────────────────────────────
def arrow(ax, x1, y1, x2, y2, color=None, lw=1.5, style="->", ls="-",
          connectionstyle="arc3,rad=0.0", zorder=3, label=""):
    color = color or C["arrow"]
    ax.annotate("", xy=(x2, y2), xytext=(x1, y1),
                arrowprops=dict(arrowstyle=style, color=color, lw=lw,
                                linestyle=ls,
                                connectionstyle=connectionstyle),
                zorder=zorder)
    if label:
        mx, my = (x1+x2)/2, (y1+y2)/2
        ax.text(mx, my+0.12, label, fontsize=6.2, color=color,
                ha="center", va="bottom", zorder=zorder+1,
                bbox=dict(facecolor=C["white"], edgecolor="none", pad=1))

def dashed_arrow(ax, x1, y1, x2, y2, color=None, lw=1.4,
                 connectionstyle="arc3,rad=0.0", label="", zorder=3):
    color = color or C["dashed"]
    arrow(ax, x1, y1, x2, y2, color=color, lw=lw, ls="--",
          connectionstyle=connectionstyle, zorder=zorder, label=label)

# ════════════════════════════════════════════════════════════════════════════
#  LAYOUT
# ════════════════════════════════════════════════════════════════════════════

# ── 1. VPC outer box ─────────────────────────────────────────────────────────
rrect(ax, 4.5, 0.5, 17.1, 13.1, fc=C["vpc_fill"], ec=C["vpc_border"],
      lw=2.5, alpha=0.6, radius=0.5, zorder=1)
ax.text(5.1, 13.3, "AWS VPC  (us-east-1  |  No NAT Gateway)",
        fontsize=11, fontweight="bold", color=C["aws_dark"], va="center", zorder=5)

# ── 2. Public subnet box ──────────────────────────────────────────────────────
rrect(ax, 4.8, 7.5, 16.5, 5.8, fc=C["public_fill"], ec=C["green"],
      lw=2, alpha=0.55, radius=0.4, zorder=1)
section_label(ax, 5.2, 13.0, "[IGW]  Public Subnets (IGW)", C["public_fill"], C["green"],
              fontsize=9, zorder=5)

# ── 3. Private subnet box ─────────────────────────────────────────────────────
rrect(ax, 4.8, 0.8, 16.5, 6.4, fc=C["private_fill"], ec=C["blue"],
      lw=2, alpha=0.45, radius=0.4, zorder=1)
section_label(ax, 5.2, 7.0, "[VPC]  Private Subnets (Isolated, No NAT)", C["private_fill"], C["blue"],
              fontsize=9, zorder=5)

# ── 4. Shared ECS cluster dashed box ─────────────────────────────────────────
rrect(ax, 14.5, 7.7, 6.5, 5.4, fc=C["ecs_fill"], ec=C["aws_orange"],
      lw=2, ls="--", alpha=0.5, radius=0.35, zorder=2)
section_label(ax, 14.9, 12.85, "[ECS]  Shared ECS Cluster", C["ecs_fill"], C["aws_orange"],
              fontsize=8.5, zorder=5)

# ── 5. CI/CD box (bottom-left) ────────────────────────────────────────────────
rrect(ax, 0.2, 0.5, 4.0, 5.5, fc=C["cicd_fill"], ec=C["aws_dark"],
      lw=2, alpha=0.6, radius=0.4, zorder=2)
ax.text(2.2, 5.75, "CI/CD", fontsize=9, fontweight="bold",
        color=C["aws_dark"], ha="center", va="center", zorder=5)
ax.text(2.2, 5.45, "(GitHub & AWS Deploy)", fontsize=7.5,
        color=C["gray"], ha="center", va="center", zorder=5)

# ════════════════════════════════════════════════════════════════════════════
#  SERVICE BOXES
# ════════════════════════════════════════════════════════════════════════════

# Client Browser
service_box(ax, 1.3, 11.0, "Client", "Browser",
            icon_color="#37474F", w=1.5, h=0.9, zorder=4)

# Route 53 + ACM
service_box(ax, 3.5, 11.0, "Route 53 + ACM", "(*.prakriti.website)",
            icon_color=C["purple"], w=1.9, h=0.95, zorder=4)

# Public ALB
service_box(ax, 7.5, 11.0, "Public ALB", ":80/:443 Live · :8080 Test",
            icon_color=C["aws_orange"], w=2.1, h=0.95, zorder=4)

# ECS Fargate: frontend-svc
service_box(ax, 17.0, 11.0, "ECS Fargate", "frontend-svc (Go+HTMX+React :8080)",
            icon_color=C["aws_orange"], w=2.4, h=1.0, zorder=4)

# API Gateway v2
service_box(ax, 7.1, 4.3, "API Gateway v2", "(api.prakriti.website)",
            icon_color=C["purple"], w=2.2, h=0.95, zorder=4)

# Internal ALB
service_box(ax, 10.3, 4.3, "Internal ALB", ":80 Live / :8080 Test",
            icon_color=C["aws_orange"], w=2.1, h=0.95, zorder=4)

# ECS Fargate: catalog-svc
service_box(ax, 16.2, 5.5, "ECS Fargate", "catalog-svc (Go :8081)",
            icon_color=C["aws_orange"], w=2.3, h=0.95, zorder=4)

# ECS Fargate: orders-svc
service_box(ax, 16.2, 3.0, "ECS Fargate", "orders-svc (Go :8082)",
            icon_color=C["aws_orange"], w=2.3, h=0.95, zorder=4)

# RDS Primary
service_box(ax, 19.5, 4.5, "RDS PostgreSQL 16", "Primary · Multi-AZ",
            icon_color=C["blue"], w=2.3, h=0.95, zorder=4)
ax.text(19.5, 3.95, "catalog & orders schemas", fontsize=6.2,
        color=C["gray"], ha="center", va="center", zorder=5)

# RDS Read Replica
service_box(ax, 19.5, 2.4, "RDS PostgreSQL", "Read Replica (Private)",
            icon_color=C["blue"], w=2.3, h=0.90, zorder=4)

# AWS CodeDeploy (inside VPC, right side)
service_box(ax, 20.9, 7.5, "AWS CodeDeploy", "(Blue/Green)",
            icon_color=C["blue"], w=2.2, h=0.95, zorder=4)

# ── CI/CD services ────────────────────────────────────────────────────────────
# GitHub Actions
service_box(ax, 1.3, 4.5, "GitHub Actions", "(OIDC)",
            icon_color="#24292E", w=1.65, h=0.90, zorder=4)

# Amazon ECR
service_box(ax, 3.0, 3.5, "Amazon ECR", "(frontend, catalog, orders)",
            icon_color=C["aws_orange"], w=1.85, h=0.90, zorder=4)

# AWS CodeDeploy (CI/CD box)
service_box(ax, 3.0, 1.5, "AWS CodeDeploy", "(Blue/Green)",
            icon_color=C["blue"], w=1.85, h=0.90, zorder=4)

# ════════════════════════════════════════════════════════════════════════════
#  TARGET GROUP PILLS
# ════════════════════════════════════════════════════════════════════════════

# Public ALB TGs
tg_pill(ax, 12.0, 11.5, "fe-tg", "(Blue)",   is_green=False, zorder=4)
tg_pill(ax, 12.0, 10.5, "fe-tg-green", "(Green)", is_green=True, zorder=4)

# Internal ALB catalog TGs
tg_pill(ax, 13.3, 5.9, "catalog-tg", "(Blue)",   is_green=False, zorder=4)
tg_pill(ax, 13.3, 5.0, "catalog-tg-green", "(Green)", is_green=True, zorder=4)

# Internal ALB orders TGs
tg_pill(ax, 13.3, 3.6, "orders-tg", "(Blue)",   is_green=False, zorder=4)
tg_pill(ax, 13.3, 2.7, "orders-tg-green", "(Green)", is_green=True, zorder=4)

# ════════════════════════════════════════════════════════════════════════════
#  ARROWS  –  Traffic flow
# ════════════════════════════════════════════════════════════════════════════

# Client → Route53
arrow(ax, 2.07, 11.0, 2.55, 11.0, color=C["arrow"], label="HTTPS")

# Route53 → Public ALB
arrow(ax, 4.45, 11.0, 6.45, 11.0, color=C["arrow"])

# Public ALB → TGs
arrow(ax, 8.6, 11.3, 11.33, 11.5, color=C["blue"],
      connectionstyle="arc3,rad=-0.15")
arrow(ax, 8.6, 10.7, 11.33, 10.5, color=C["green"],
      connectionstyle="arc3,rad=0.15")

# TGs → ECS frontend
arrow(ax, 12.68, 11.5, 15.8, 11.1, color=C["blue"])
arrow(ax, 12.68, 10.5, 15.8, 10.9, color=C["green"])

# Public ALB → API Gateway (dashed, internal path)
dashed_arrow(ax, 7.5, 10.52, 7.1, 5.28,
             connectionstyle="arc3,rad=0.3", color=C["purple"])

# API GW → Internal ALB (VPC Link)
arrow(ax, 8.2, 4.3, 9.25, 4.3, color=C["purple"], label="VPC Link")

# Internal ALB → catalog TGs
ax.text(11.3, 5.6, "/api/catalog/*", fontsize=6.2, color=C["gray"],
        ha="center", va="center", style="italic", zorder=5)
arrow(ax, 11.4, 4.65, 12.63, 5.9, color=C["blue"],
      connectionstyle="arc3,rad=-0.15")
arrow(ax, 11.4, 4.3, 12.63, 5.0, color=C["green"],
      connectionstyle="arc3,rad=0.1")

# Internal ALB → orders TGs
ax.text(11.3, 3.1, "/api/orders/*", fontsize=6.2, color=C["gray"],
        ha="center", va="center", style="italic", zorder=5)
arrow(ax, 11.4, 3.95, 12.63, 3.6, color=C["blue"],
      connectionstyle="arc3,rad=-0.1")
arrow(ax, 11.4, 3.65, 12.63, 2.7, color=C["green"],
      connectionstyle="arc3,rad=0.15")

# catalog TGs → catalog-svc
arrow(ax, 13.98, 5.9, 15.08, 5.6, color=C["blue"])
arrow(ax, 13.98, 5.0, 15.08, 5.3, color=C["green"])

# orders TGs → orders-svc
arrow(ax, 13.98, 3.6, 15.08, 3.1, color=C["blue"])
arrow(ax, 13.98, 2.7, 15.08, 2.9, color=C["green"])

# catalog-svc → RDS Primary
arrow(ax, 17.35, 5.1, 18.35, 4.85, color=C["blue"])

# orders-svc → RDS Primary
arrow(ax, 17.35, 2.9, 18.35, 4.15, color=C["blue"],
      connectionstyle="arc3,rad=-0.2")

# RDS Primary → RDS Replica (async replication)
arrow(ax, 19.5, 4.03, 19.5, 3.35, color=C["blue"], lw=1.3,
      label="Async\nReplication")

# CodeDeploy (VPC) → ECS services  (dashed blue/green shifting)
dashed_arrow(ax, 19.8, 7.5, 17.5, 7.5, color=C["blue"],
             connectionstyle="arc3,rad=0.0")
ax.text(18.65, 7.65, "Blue/Green traffic shifting",
        fontsize=6.5, color=C["blue"], ha="center", va="center",
        style="italic", zorder=5)

dashed_arrow(ax, 20.9, 7.03, 17.35, 5.9, color=C["blue"],
             connectionstyle="arc3,rad=0.3")
ax.text(19.5, 6.6, "Blue/Green traffic shifting",
        fontsize=6.5, color=C["blue"], ha="center", va="center",
        style="italic", zorder=5)

dashed_arrow(ax, 20.9, 7.03, 17.35, 3.3, color=C["blue"],
             connectionstyle="arc3,rad=0.4")
ax.text(20.1, 5.0, "Blue/Green traffic shifting",
        fontsize=6.5, color=C["blue"], ha="center", va="center",
        style="italic", zorder=5)

# ── CI/CD arrows ──────────────────────────────────────────────────────────────
# GitHub → ECR
arrow(ax, 1.9, 4.1, 2.08, 3.85, color=C["aws_dark"], label="Push Docker\nImages")

# GitHub → CodeDeploy (CI/CD)
arrow(ax, 1.9, 3.95, 2.08, 1.95, color=C["aws_dark"],
      connectionstyle="arc3,rad=0.3", label="Trigger\nDeploy")

# CI/CD CodeDeploy → VPC CodeDeploy (dashed)
dashed_arrow(ax, 3.9, 1.5, 19.8, 7.1,
             connectionstyle="arc3,rad=-0.15", color=C["gray"])

# ECR → ECS (dashed)
dashed_arrow(ax, 3.93, 3.5, 15.8, 10.6,
             connectionstyle="arc3,rad=-0.1", color=C["gray"])

# ════════════════════════════════════════════════════════════════════════════
#  LEGEND
# ════════════════════════════════════════════════════════════════════════════
leg_x, leg_y = 0.3, 7.6
rrect(ax, leg_x, leg_y, 3.8, 5.6, fc=C["white"], ec=C["gray"],
      lw=1.2, radius=0.3, zorder=4)
ax.text(leg_x + 1.9, leg_y + 5.3, "Legend", fontsize=9, fontweight="bold",
        color=C["aws_dark"], ha="center", va="center", zorder=5)

items = [
    (C["arrow"],   "-",  "Live traffic"),
    (C["blue"],    "-",  "Blue deployment"),
    (C["green"],   "-",  "Green deployment"),
    (C["purple"],  "-",  "API routing"),
    (C["gray"],    "--", "CI/CD pipeline"),
    (C["blue"],    "--", "Blue/Green shift"),
]
for i, (clr, ls, lbl) in enumerate(items):
    yy = leg_y + 4.7 - i * 0.72
    ax.plot([leg_x + 0.25, leg_x + 1.0], [yy, yy],
            color=clr, lw=2, linestyle=ls, zorder=5)
    if ls == "-":
        ax.annotate("", xy=(leg_x + 1.0, yy), xytext=(leg_x + 0.9, yy),
                    arrowprops=dict(arrowstyle="->", color=clr, lw=1.5), zorder=5)
    ax.text(leg_x + 1.15, yy, lbl, fontsize=7.5, color=C["aws_dark"],
            va="center", zorder=5)

# ════════════════════════════════════════════════════════════════════════════
#  TITLE & FOOTER
# ════════════════════════════════════════════════════════════════════════════
fig.text(0.5, 0.97,
         "AWS Architecture — prakriti.website  |  ECS Fargate Blue/Green · RDS Multi-AZ · API Gateway",
         fontsize=13, fontweight="bold", color=C["aws_dark"],
         ha="center", va="top",
         bbox=dict(facecolor=C["aws_orange"], edgecolor="none",
                   boxstyle="round,pad=0.4", alpha=0.15))

fig.text(0.5, 0.005,
         "Region: us-east-1  ·  VPC: No NAT Gateway  ·  TLS via ACM  ·  OIDC-based CI/CD",
         fontsize=8, color=C["gray"], ha="center", va="bottom")

# ════════════════════════════════════════════════════════════════════════════
#  SAVE
# ════════════════════════════════════════════════════════════════════════════
out = r"R:\Devops territory\aws-devops\docs\aws-architecture.png"
plt.tight_layout(rect=[0, 0.015, 1, 0.965])
plt.savefig(out, dpi=180, bbox_inches="tight",
            facecolor=fig.get_facecolor(), edgecolor="none")
plt.close()
print(f"Saved -> {out}")
