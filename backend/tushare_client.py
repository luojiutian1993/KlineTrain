import os
import time
import concurrent.futures
import tinyshare as ts
import pandas as pd
from typing import List, Optional
from datetime import datetime, timedelta


class TushareClient:
    def __init__(self, token: str = None):
        self.token = token or os.getenv('TUSHARE_TOKEN') or 'AQ6vr126lt1Fh9Ibn5Igj6dt8xjX7Ri8ye55fcpAn7k1oM9vu0C0tPC6f2bcb5bd'
        ts.set_token(self.token)
        self.pro = ts.pro_api()
        self.last_call_time = 0
        self.min_interval = 1.0
        self._executor = concurrent.futures.ThreadPoolExecutor(max_workers=10)

    def _rate_limit(self):
        now = time.time()
        elapsed = now - self.last_call_time
        if elapsed < self.min_interval:
            time.sleep(self.min_interval - elapsed)
        self.last_call_time = time.time()

    def _safe_call(self, api_name, **kwargs):
        self._rate_limit()
        try:
            return self.pro.query(api_name, **kwargs)
        except Exception as e:
            if '频率超限' in str(e):
                time.sleep(2)
                self.last_call_time = time.time()
                return self.pro.query(api_name, **kwargs)
            raise

    def get_trade_days(self, end_date: str, count: int = 66) -> List[str]:
        if len(end_date) == 8 and '-' not in end_date:
            end_date_dt = datetime.strptime(end_date, '%Y%m%d')
        else:
            end_date_dt = datetime.strptime(end_date, '%Y-%m-%d')
        start_date = (end_date_dt - timedelta(days=count * 2)).strftime('%Y%m%d')
        end_date_fmt = end_date.replace('-', '')
        
        df = self._safe_call(
            'trade_cal',
            start_date=start_date,
            end_date=end_date_fmt,
            is_open='1'
        )
        
        if df is None or df.empty:
            return []
        
        df = df.sort_values('cal_date')
        return df['cal_date'].tail(count).tolist()

    def get_sw_industries(self, level: str = 'L3') -> pd.DataFrame:
        df = self._safe_call('index_basic', market='SW')
        if df is None or df.empty:
            return pd.DataFrame()
        
        df = df.rename(columns={
            'ts_code': 'index_code',
            'name': 'industry_name'
        })
        
        level_map = {'L1': 1, 'L2': 2, 'L3': 3}
        level_num = level_map.get(level, 3)
        
        if level_num == 1:
            df = df[df['index_code'].str.match(r'^8010\d{2}\.SI$')]
        elif level_num == 2:
            df = df[df['index_code'].str.match(r'^801\d{3}\.SI$')]
        else:
            df = df[df['index_code'].str.match(r'^801\d{3}\.SI$')]
        
        return df

    def get_concept_list(self) -> pd.DataFrame:
        try:
            df = self._safe_call('concept_list')
            return df if df is not None else pd.DataFrame()
        except Exception:
            return pd.DataFrame()

    def get_index_member(self, index_code: str, date: str = None) -> pd.DataFrame:
        try:
            params = {'index_code': index_code}
            if date:
                params['trade_date'] = date.replace('-', '')
            df = self._safe_call('index_member', **params)
            return df if df is not None else pd.DataFrame()
        except Exception:
            return pd.DataFrame()

    def get_concept_detail(self, concept_id: str) -> pd.DataFrame:
        try:
            df = self._safe_call('concept_detail', id=concept_id)
            return df if df is not None else pd.DataFrame()
        except Exception:
            return pd.DataFrame()

    def get_stock_basic(self) -> pd.DataFrame:
        df = self._safe_call('stock_basic', list_status='L')
        return df if df is not None else pd.DataFrame()

    def get_daily_basic(self, trade_date: str) -> pd.DataFrame:
        df = self._safe_call(
            'daily_basic',
            trade_date=trade_date.replace('-', ''),
            fields='ts_code,circ_mv'
        )
        return df if df is not None else pd.DataFrame()

    def get_daily(self, ts_codes: List[str], start_date: str, end_date: str) -> pd.DataFrame:
        all_dfs = []
        batch_size = 500
        
        for i in range(0, len(ts_codes), batch_size):
            batch = ts_codes[i:i+batch_size]
            ts_code_str = ','.join(batch)
            
            df = self._safe_call(
                'daily',
                ts_code=ts_code_str,
                start_date=start_date.replace('-', ''),
                end_date=end_date.replace('-', ''),
                fields='ts_code,trade_date,close,amount,pct_chg,name'
            )
            
            if df is not None and not df.empty:
                all_dfs.append(df)
        
        return pd.concat(all_dfs, ignore_index=True) if all_dfs else pd.DataFrame()

    def get_index_members_batch(self, index_codes: List[str]) -> dict:
        results = {}
        
        def fetch_member(code):
            try:
                df = self._safe_call('index_member', index_code=code)
                return code, df if df is not None and not df.empty else None
            except Exception:
                return code, None
        
        with concurrent.futures.ThreadPoolExecutor(max_workers=8) as executor:
            futures = {executor.submit(fetch_member, code): code for code in index_codes}
            for future in concurrent.futures.as_completed(futures):
                code, df = future.result()
                if df is not None:
                    results[code] = df
        
        return results

    def verify_token(self) -> bool:
        try:
            df = self._safe_call(
                'trade_cal',
                start_date='20260101',
                end_date='20260105',
                is_open='1'
            )
            return df is not None and not df.empty
        except Exception:
            return False
