# =============================================================================
# Brisk IT Helpdesk (Zammad Headless + Custom Rails Overlay + SvelteKit UI)
# Unified Operational Makefile
# =============================================================================

COMPOSE_DIR := zammad-docker-compose
COMPOSE     := docker compose --project-directory $(COMPOSE_DIR) \
               -f $(COMPOSE_DIR)/docker-compose.yml \
               -f $(COMPOSE_DIR)/docker-compose.override.yml

.PHONY: help setup sync-config init-env config up down ps \
        build-fe dev-fe check-fe restart-be migrate stats searchindex \
        logs logs-be logs-fe pull-upstream

help:
	@echo "=================================================================="
	@echo "  Brisk / Ticket-In — Perintah Operasional Project"
	@echo "=================================================================="
	@echo "  Setup & Validasi:"
	@echo "    make setup         Clone zammad-docker-compose resmi (jika belum ada) + init .env + sync"
	@echo "    make init-env      Salin .env.example ke zammad-docker-compose/.env (jika belum ada)"
	@echo "    make sync-config   Sinkronkan docker-compose.override.yml ke zammad-docker-compose/"
	@echo "    make config        Validasi konfigurasi gabungan Docker Compose"
	@echo ""
	@echo "  Lifecycle Stack Utama:"
	@echo "    make up            Jalankan seluruh stack (1 pintu masuk via zammad-frontend)"
	@echo "    make down          Matikan seluruh container"
	@echo "    make ps            Cek status semua container"
	@echo ""
	@echo "  Frontend (SvelteKit + Tailwind v4):"
	@echo "    make build-fe      Build ulang & update container zammad-frontend"
	@echo "    make dev-fe        Jalankan Vite dev server lokal (proxy ke 127.0.0.1:8000)"
	@echo "    make check-fe      Jalankan svelte-check / TypeScript check"
	@echo ""
	@echo "  Backend (Ruby/Rails Overlay):"
	@echo "    make restart-be    Restart railsserver, scheduler, dan websocket"
	@echo "    make migrate       Jalankan migrasi database Rails (db:migrate)"
	@echo "    make stats         Force refresh statistik dashboard (Stats.generate)"
	@echo "    make searchindex   Rebuild index Elasticsearch Zammad"
	@echo ""
	@echo "  Monitoring & Upgrade:"
	@echo "    make logs          Lihat semua log container"
	@echo "    make logs-be       Lihat log zammad-railsserver"
	@echo "    make logs-fe       Lihat log zammad-frontend"
	@echo "    make pull-upstream Pull image resmi Zammad terbaru sesuai tag"
	@echo "=================================================================="

setup:
	@if [ ! -d "$(COMPOSE_DIR)/.git" ]; then \
		echo "[SETUP] Mengunduh zammad-docker-compose resmi dari upstream..."; \
		git clone https://github.com/zammad/zammad-docker-compose.git $(COMPOSE_DIR); \
	else \
		echo "[INFO] Folder $(COMPOSE_DIR)/ sudah tersedia."; \
	fi
	@$(MAKE) --no-print-directory init-env
	@$(MAKE) --no-print-directory sync-config
	@echo "[OK] Setup awal selesai. Jalankan 'make up' untuk menyalakan seluruh layanan."

sync-config:
	@if [ ! -d "$(COMPOSE_DIR)" ]; then \
		echo "[ERROR] Folder $(COMPOSE_DIR)/ belum ada. Jalankan 'make setup' terlebih dahulu."; \
		exit 1; \
	fi
	@cp -f docker-compose.override.yml $(COMPOSE_DIR)/docker-compose.override.yml
	@echo "[OK] docker-compose.override.yml tersinkron ke $(COMPOSE_DIR)/"

init-env:
	@if [ ! -f $(COMPOSE_DIR)/.env ]; then \
		cp .env.example $(COMPOSE_DIR)/.env; \
		echo "[OK] $(COMPOSE_DIR)/.env dibuat dari .env.example"; \
	else \
		echo "[INFO] $(COMPOSE_DIR)/.env sudah ada, tidak ditimpa."; \
	fi

config: sync-config
	@$(COMPOSE) config --quiet
	@echo "[OK] Konfigurasi Docker Compose valid dan portabel."

up: sync-config
	$(COMPOSE) up -d --build

down:
	$(COMPOSE) down

ps:
	$(COMPOSE) ps

build-fe: sync-config
	$(COMPOSE) up -d --build zammad-frontend

dev-fe:
	npm --prefix Zammad-Frontend run dev

check-fe:
	npm --prefix Zammad-Frontend run check

restart-be: sync-config
	$(COMPOSE) restart zammad-railsserver zammad-scheduler zammad-websocket

migrate:
	$(COMPOSE) exec zammad-railsserver bundle exec rails db:migrate

stats:
	$(COMPOSE) exec zammad-railsserver bundle exec rails runner "Stats.generate"

searchindex:
	$(COMPOSE) exec zammad-railsserver bundle exec rake zammad:searchindex:rebuild

logs:
	$(COMPOSE) logs -f --tail=100

logs-be:
	$(COMPOSE) logs -f --tail=100 zammad-railsserver

logs-fe:
	$(COMPOSE) logs -f --tail=100 zammad-frontend

pull-upstream: sync-config
	$(COMPOSE) pull
