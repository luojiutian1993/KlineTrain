import sqlite3
import json
import os
from datetime import datetime, timedelta


class CacheManager:
    def __init__(self, db_path: str = None, ttl_hours: int = 24):
        self.db_path = db_path or os.path.join(os.path.dirname(__file__), 'cache.db')
        self.ttl_hours = ttl_hours
        self._init_db()

    def _init_db(self):
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            cursor.execute('''
                CREATE TABLE IF NOT EXISTS cache_data (
                    key TEXT PRIMARY KEY,
                    value TEXT NOT NULL,
                    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
                )
            ''')
            cursor.execute('''
                CREATE INDEX IF NOT EXISTS idx_cache_key ON cache_data(key)
            ''')
            cursor.execute('''
                CREATE INDEX IF NOT EXISTS idx_cache_created ON cache_data(created_at)
            ''')
            conn.commit()

    def _get(self, key: str):
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            cursor.execute('SELECT value, created_at FROM cache_data WHERE key = ?', (key,))
            result = cursor.fetchone()
            if result:
                value, created_at = result
                created_dt = datetime.fromisoformat(created_at)
                if datetime.now() - created_dt < timedelta(hours=self.ttl_hours):
                    try:
                        return json.loads(value)
                    except json.JSONDecodeError:
                        return None
                else:
                    cursor.execute('DELETE FROM cache_data WHERE key = ?', (key,))
                    conn.commit()
        return None

    def _set(self, key: str, value):
        serialized = json.dumps(value, default=str)
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            cursor.execute('''
                INSERT OR REPLACE INTO cache_data (key, value, created_at)
                VALUES (?, ?, ?)
            ''', (key, serialized, datetime.now().isoformat()))
            conn.commit()

    def _clear_expired(self):
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            cutoff = (datetime.now() - timedelta(hours=self.ttl_hours)).isoformat()
            cursor.execute('DELETE FROM cache_data WHERE created_at < ?', (cutoff,))
            conn.commit()

    def get_industries(self, key: str):
        data = self._get(f'industry_{key}')
        if data is not None:
            import pandas as pd
            return pd.DataFrame(data)
        return None

    def set_industries(self, key: str, value):
        self._set(f'industry_{key}', value.to_dict('records'))

    def get_concepts(self, key: str):
        data = self._get(f'concept_{key}')
        if data is not None:
            import pandas as pd
            return pd.DataFrame(data)
        return None

    def set_concepts(self, key: str, value):
        self._set(f'concept_{key}', value.to_dict('records'))

    def get_members(self, key: str):
        data = self._get(f'member_{key}')
        if data is not None:
            import pandas as pd
            return pd.DataFrame(data)
        return None

    def set_members(self, key: str, value):
        self._set(f'member_{key}', value.to_dict('records'))

    def get_stocks(self, key: str):
        data = self._get(f'stock_{key}')
        if data is not None:
            import pandas as pd
            return pd.DataFrame(data)
        return None

    def set_stocks(self, key: str, value):
        self._set(f'stock_{key}', value.to_dict('records'))

    def get_kline(self, key: str):
        data = self._get(f'kline_{key}')
        if data is not None:
            import pandas as pd
            return pd.DataFrame(data)
        return None

    def set_kline(self, key: str, value):
        self._set(f'kline_{key}', value.to_dict('records'))

    def get_hot_sectors(self, key: str):
        return self._get(f'hot_{key}')

    def set_hot_sectors(self, key: str, value):
        self._set(f'hot_{key}', value)

    def clear_all(self):
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            cursor.execute('DELETE FROM cache_data')
            conn.commit()
