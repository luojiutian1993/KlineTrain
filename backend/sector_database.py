import sqlite3
import json
import os
from datetime import datetime, timedelta
from typing import List, Dict, Optional, Tuple
import pandas as pd


class SectorDatabase:
    def __init__(self, db_path: str = None):
        self.db_path = db_path or os.path.join(os.path.dirname(__file__), 'sector_data.db')
        self._init_db()

    def _init_db(self):
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            
            cursor.execute('''
                CREATE TABLE IF NOT EXISTS sectors (
                    sector_code TEXT PRIMARY KEY,
                    sector_name TEXT NOT NULL,
                    sector_type TEXT NOT NULL,
                    level TEXT,
                    parent_code TEXT,
                    stock_count INTEGER DEFAULT 0,
                    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
                )
            ''')
            
            cursor.execute('''
                CREATE TABLE IF NOT EXISTS sector_members (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    sector_code TEXT NOT NULL,
                    ts_code TEXT NOT NULL,
                    stock_name TEXT,
                    effective_date TEXT NOT NULL,
                    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                    FOREIGN KEY (sector_code) REFERENCES sectors(sector_code)
                )
            ''')
            
            cursor.execute('''
                CREATE TABLE IF NOT EXISTS sector_daily_data (
                    sector_code TEXT NOT NULL,
                    trade_date TEXT NOT NULL,
                    today_return REAL,
                    rps_5 REAL,
                    rps_10 REAL,
                    rps_15 REAL,
                    rps_20 REAL,
                    rps_50 REAL,
                    is_breakout INTEGER DEFAULT 0,
                    breakout_days_ago INTEGER,
                    turnover_rate REAL,
                    market_cap REAL,
                    stock_count INTEGER,
                    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                    PRIMARY KEY (sector_code, trade_date)
                )
            ''')
            
            cursor.execute('''
                CREATE TABLE IF NOT EXISTS hot_sectors_result (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    trade_date TEXT NOT NULL,
                    sector_code TEXT NOT NULL,
                    sector_name TEXT NOT NULL,
                    rank INTEGER,
                    is_hot INTEGER DEFAULT 1,
                    occurrences INTEGER DEFAULT 1,
                    first_date TEXT,
                    today_return REAL,
                    rps_values TEXT,
                    top_stocks TEXT,
                    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                    FOREIGN KEY (sector_code) REFERENCES sectors(sector_code)
                )
            ''')
            
            cursor.execute('''
                CREATE TABLE IF NOT EXISTS data_sync_log (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    sync_type TEXT NOT NULL,
                    target_date TEXT NOT NULL,
                    status TEXT NOT NULL,
                    records_count INTEGER DEFAULT 0,
                    error_message TEXT,
                    start_time TIMESTAMP,
                    end_time TIMESTAMP
                )
            ''')
            
            cursor.execute('CREATE INDEX IF NOT EXISTS idx_sector_members_code ON sector_members(sector_code)')
            cursor.execute('CREATE INDEX IF NOT EXISTS idx_sector_members_ts ON sector_members(ts_code)')
            cursor.execute('CREATE INDEX IF NOT EXISTS idx_daily_date ON sector_daily_data(trade_date)')
            cursor.execute('CREATE INDEX IF NOT EXISTS idx_daily_sector_date ON sector_daily_data(sector_code, trade_date)')
            cursor.execute('CREATE INDEX IF NOT EXISTS idx_hot_date ON hot_sectors_result(trade_date)')
            cursor.execute('CREATE INDEX IF NOT EXISTS idx_hot_sector ON hot_sectors_result(sector_code)')
            cursor.execute('CREATE INDEX IF NOT EXISTS idx_sync_type_date ON data_sync_log(sync_type, target_date)')
            
            conn.commit()

    def save_sectors(self, sectors: List[Dict]):
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            for sector in sectors:
                cursor.execute('''
                    INSERT OR REPLACE INTO sectors (
                        sector_code, sector_name, sector_type, level, 
                        parent_code, stock_count, updated_at
                    ) VALUES (?, ?, ?, ?, ?, ?, ?)
                ''', (
                    sector.get('sector_code'),
                    sector.get('sector_name'),
                    sector.get('sector_type', 'industry'),
                    sector.get('level'),
                    sector.get('parent_code'),
                    sector.get('stock_count', 0),
                    datetime.now().isoformat()
                ))
            conn.commit()

    def save_sector_members(self, sector_code: str, members: List[Dict], effective_date: str):
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            for member in members:
                cursor.execute('''
                    INSERT OR REPLACE INTO sector_members (
                        sector_code, ts_code, stock_name, effective_date
                    ) VALUES (?, ?, ?, ?)
                ''', (
                    sector_code,
                    member.get('ts_code'),
                    member.get('stock_name'),
                    effective_date
                ))
            conn.commit()

    def save_sector_daily_data(self, daily_data: List[Dict]):
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            for data in daily_data:
                cursor.execute('''
                    INSERT OR REPLACE INTO sector_daily_data (
                        sector_code, trade_date, today_return, rps_5, rps_10,
                        rps_15, rps_20, rps_50, is_breakout, breakout_days_ago,
                        turnover_rate, market_cap, stock_count
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ''', (
                    data.get('sector_code'),
                    data.get('trade_date'),
                    data.get('today_return'),
                    data.get('rps_5'),
                    data.get('rps_10'),
                    data.get('rps_15'),
                    data.get('rps_20'),
                    data.get('rps_50'),
                    1 if data.get('is_breakout') else 0,
                    data.get('breakout_days_ago'),
                    data.get('turnover_rate'),
                    data.get('market_cap'),
                    data.get('stock_count')
                ))
            conn.commit()

    def save_hot_sectors_result(self, trade_date: str, hot_sectors: List[Dict]):
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            for idx, sector in enumerate(hot_sectors):
                cursor.execute('''
                    INSERT OR REPLACE INTO hot_sectors_result (
                        trade_date, sector_code, sector_name, rank, is_hot,
                        occurrences, first_date, today_return, rps_values, top_stocks
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ''', (
                    trade_date,
                    sector.get('code'),
                    sector.get('name'),
                    idx + 1,
                    1,
                    sector.get('occurrences', 1),
                    sector.get('first_date'),
                    sector.get('today_return'),
                    json.dumps(sector.get('rps_values', {}), default=str),
                    json.dumps(sector.get('top_stocks', []), default=str)
                ))
            conn.commit()

    def log_sync(self, sync_type: str, target_date: str, status: str, 
                 records_count: int = 0, error_message: str = None,
                 start_time: datetime = None, end_time: datetime = None):
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            cursor.execute('''
                INSERT INTO data_sync_log (
                    sync_type, target_date, status, records_count, error_message,
                    start_time, end_time
                ) VALUES (?, ?, ?, ?, ?, ?, ?)
            ''', (
                sync_type,
                target_date,
                status,
                records_count,
                error_message,
                start_time.isoformat() if start_time else None,
                end_time.isoformat() if end_time else None
            ))
            conn.commit()

    def get_sectors(self, sector_type: str = None) -> pd.DataFrame:
        with sqlite3.connect(self.db_path) as conn:
            query = 'SELECT * FROM sectors'
            params = []
            if sector_type:
                query += ' WHERE sector_type = ?'
                params.append(sector_type)
            df = pd.read_sql_query(query, conn, params=params)
        return df

    def get_sector_members(self, sector_code: str) -> pd.DataFrame:
        with sqlite3.connect(self.db_path) as conn:
            df = pd.read_sql_query(
                'SELECT * FROM sector_members WHERE sector_code = ?',
                conn,
                params=[sector_code]
            )
        return df

    def get_sector_daily_data(self, sector_code: str, start_date: str = None, 
                             end_date: str = None) -> pd.DataFrame:
        with sqlite3.connect(self.db_path) as conn:
            query = 'SELECT * FROM sector_daily_data WHERE sector_code = ?'
            params = [sector_code]
            if start_date:
                query += ' AND trade_date >= ?'
                params.append(start_date)
            if end_date:
                query += ' AND trade_date <= ?'
                params.append(end_date)
            query += ' ORDER BY trade_date ASC'
            df = pd.read_sql_query(query, conn, params=params)
        return df

    def get_hot_sectors_by_date(self, trade_date: str) -> pd.DataFrame:
        with sqlite3.connect(self.db_path) as conn:
            df = pd.read_sql_query(
                'SELECT * FROM hot_sectors_result WHERE trade_date = ? AND is_hot = 1 ORDER BY rank ASC',
                conn,
                params=[trade_date]
            )
        return df

    def get_hot_sectors_history(self, start_date: str, end_date: str) -> pd.DataFrame:
        with sqlite3.connect(self.db_path) as conn:
            df = pd.read_sql_query(
                '''
                SELECT * FROM hot_sectors_result 
                WHERE trade_date >= ? AND trade_date <= ? AND is_hot = 1 
                ORDER BY trade_date DESC, rank ASC
                ''',
                conn,
                params=[start_date, end_date]
            )
        return df

    def get_sync_logs(self, sync_type: str = None, limit: int = 50) -> pd.DataFrame:
        with sqlite3.connect(self.db_path) as conn:
            query = 'SELECT * FROM data_sync_log'
            params = []
            if sync_type:
                query += ' WHERE sync_type = ?'
                params.append(sync_type)
            query += ' ORDER BY id DESC LIMIT ?'
            params.append(limit)
            df = pd.read_sql_query(query, conn, params=params)
        return df

    def is_date_synced(self, trade_date: str) -> bool:
        normalized_date = trade_date.replace('-', '')
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            cursor.execute(
                'SELECT COUNT(*) FROM data_sync_log WHERE sync_type = ? AND target_date = ? AND status = ?',
                ('hot', normalized_date, 'success')
            )
            result = cursor.fetchone()
        return result[0] > 0

    def get_latest_synced_date(self) -> Optional[str]:
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            cursor.execute(
                'SELECT target_date FROM data_sync_log WHERE sync_type = ? AND status = ? ORDER BY target_date DESC LIMIT 1',
                ('hot', 'success')
            )
            result = cursor.fetchone()
        return result[0] if result else None

    def get_all_sector_codes(self) -> List[str]:
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            cursor.execute('SELECT sector_code FROM sectors')
            results = cursor.fetchall()
        return [r[0] for r in results]

    def clear_daily_data(self, trade_date: str):
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            cursor.execute('DELETE FROM sector_daily_data WHERE trade_date = ?', (trade_date,))
            cursor.execute('DELETE FROM hot_sectors_result WHERE trade_date = ?', (trade_date,))
            conn.commit()

    def get_stocks_by_sector(self, sector_code: str) -> List[Dict]:
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            cursor.execute('''
                SELECT sm.ts_code, sm.stock_name, s.sector_name
                FROM sector_members sm
                JOIN sectors s ON sm.sector_code = s.sector_code
                WHERE sm.sector_code = ?
            ''', (sector_code,))
            results = cursor.fetchall()
        return [{
            'ts_code': r[0],
            'stock_name': r[1],
            'sector_name': r[2]
        } for r in results]

    def get_sector_by_stock(self, ts_code: str) -> List[Dict]:
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            cursor.execute('''
                SELECT s.sector_code, s.sector_name, s.sector_type
                FROM sector_members sm
                JOIN sectors s ON sm.sector_code = s.sector_code
                WHERE sm.ts_code = ?
            ''', (ts_code,))
            results = cursor.fetchall()
        return [{
            'sector_code': r[0],
            'sector_name': r[1],
            'sector_type': r[2]
        } for r in results]

    def get_database_stats(self) -> Dict:
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            
            cursor.execute('SELECT COUNT(*) FROM sectors')
            sector_count = cursor.fetchone()[0]
            
            cursor.execute('SELECT COUNT(*) FROM sector_members')
            member_count = cursor.fetchone()[0]
            
            cursor.execute('SELECT COUNT(*) FROM sector_daily_data')
            daily_count = cursor.fetchone()[0]
            
            cursor.execute('SELECT COUNT(DISTINCT trade_date) FROM sector_daily_data')
            date_count = cursor.fetchone()[0]
            
            cursor.execute('SELECT COUNT(*) FROM hot_sectors_result')
            hot_count = cursor.fetchone()[0]
            
            cursor.execute('SELECT COUNT(DISTINCT trade_date) FROM hot_sectors_result')
            hot_date_count = cursor.fetchone()[0]

        return {
            'sector_count': sector_count,
            'member_count': member_count,
            'daily_data_count': daily_count,
            'daily_date_count': date_count,
            'hot_sectors_count': hot_count,
            'hot_sectors_date_count': hot_date_count
        }