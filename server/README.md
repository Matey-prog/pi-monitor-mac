# Pi Monitor API server

This directory contains the Raspberry Pi backend: FastAPI endpoints, SQLite history collection, Docker Compose files, and a fixed-target container snapshot helper.

Start with the [complete setup guide](../docs/INSTALL.md), available in Ukrainian and English. Create `server/.env` locally from `config.example.env`; never commit the real token. The API is intended to be reachable through Tailscale Serve, not through a public WAN port.
