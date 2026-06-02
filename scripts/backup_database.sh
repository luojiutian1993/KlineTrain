#!/bin/bash

BACKUP_DIR="/Users/lin/dev/KlineTrain/backup/database"
SOURCE_DB="/Users/lin/dev/KlineTrain/lib/data/database/stock_data.db"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="$BACKUP_DIR/stock_data_backup_$TIMESTAMP.db"

mkdir -p "$BACKUP_DIR"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting database backup..."

if [ -f "$SOURCE_DB" ]; then
    sqlite3 "$SOURCE_DB" "PRAGMA wal_checkpoint(TRUNCATE);"
    
    cp "$SOURCE_DB" "$BACKUP_FILE"
    
    if [ $? -eq 0 ]; then
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] Backup successful: $BACKUP_FILE"
        
        find "$BACKUP_DIR" -name "stock_data_backup_*.db" -type f -mtime +7 -delete
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] Cleaned up backups older than 7 days"
    else
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] Backup failed!"
        exit 1
    fi
else
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Source database not found: $SOURCE_DB"
    exit 1
fi

exit 0