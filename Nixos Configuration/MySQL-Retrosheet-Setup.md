# MySQL & Retrosheet Database Configuration

## Overview
Configured MySQL/MariaDB with automatic retrosheet database and schema initialization.

## Location
`system/app/mysql.nix`

## Key Configuration

### Database & User Setup
- **Database**: `retrosheet` - created automatically via `ensureDatabases`
- **User**: `sean` - created with unix socket authentication
- **Permissions**: Full privileges on `retrosheet.*`
- **Authentication**: Unix socket (no password needed, just run `mariadb`)

### Automatic Schema Initialization
Created systemd service `retrosheet-schema-init.service` that:
1. Runs after MySQL starts
2. Checks if retrosheet tables exist
3. If no tables found, loads schema from `~/Github/retrosheet/load/retrosheet_table_schema.sql`
4. Idempotent - safe to run multiple times

### Tables Created
- `events` - play-by-play baseball event data
- `events_bck` - backup table
- `games` - game metadata
- `games_bck` - backup table
- `subs` - player substitutions

## Persistence
MySQL data persists via impermanence:
- Data location: `/var/lib/mysql`
- Persisted to: `/persist/system/var/lib/mysql`
- Configured in: `impermanence.nix`

## Usage

### Accessing Database
```bash
# No -u flag needed with unix socket auth
mariadb retrosheet -e "SHOW TABLES;"

# Load data into tables
mariadb retrosheet < data.sql
```

### Rebuilding from Scratch
```bash
# Drop database
mariadb -e "DROP DATABASE retrosheet;"

# Rebuild - will recreate database and tables
sudo nixos-rebuild switch --flake .#nixos
```

### Complete Wipe (including persisted data)
```bash
sudo systemctl stop mysql.service
sudo rm -rf /var/lib/mysql/*
sudo rm -rf /persist/system/var/lib/mysql/*
sudo nixos-rebuild switch --flake .#nixos
```

## Technical Details

### Service Dependencies
- `after`: `mysql.service`, `mysql-ensure-users.service`
- `requires`: `mysql.service`
- Runs as: root (to read SQL file from home directory)
- Executes MariaDB as: mysql user (via `sudo -u mysql` for proper authentication)

### How It Works
1. MySQL service starts and creates database + user via `ensureUsers`
2. `retrosheet-schema-init` service waits for MySQL to be ready
3. Service checks table count in retrosheet database
4. If zero tables, loads schema from repository
5. On subsequent boots, tables exist so schema loading is skipped

## Benefits
- ✅ Fully declarative configuration
- ✅ Works on fresh installs without manual intervention
- ✅ Idempotent - safe to rebuild repeatedly
- ✅ Data persists across reboots
- ✅ Schema automatically loaded from repository
- ✅ No passwords needed (unix socket authentication)

## Troubleshooting

### MyISAM Table Corruption
If you see errors like "Can't find file: './retrosheet/games.MYI'":
```bash
# Option 1: Repair the table
mariadb retrosheet -e "REPAIR TABLE games;"

# Option 2: Drop and recreate (recommended)
mariadb -e "DROP DATABASE retrosheet;"
sudo nixos-rebuild switch --flake .#nixos
```

## Date Created
2026-02-13
