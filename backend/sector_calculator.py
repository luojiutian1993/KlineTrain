import numpy as np
import pandas as pd
from datetime import datetime
from typing import List, Dict, Tuple, Optional


class SectorCalculator:
    @staticmethod
    def calculate_daily_returns(close_matrix: pd.DataFrame) -> pd.DataFrame:
        return close_matrix.pct_change().iloc[1:]

    @staticmethod
    def calculate_market_cap_weighted_return(
        daily_ret_matrix: pd.DataFrame,
        market_caps: pd.Series
    ) -> pd.Series:
        weights = market_caps / market_caps.sum()
        weights = weights.reindex(daily_ret_matrix.columns).fillna(0)
        return daily_ret_matrix.fillna(0).dot(weights)

    @staticmethod
    def calculate_rps(hist_ret_df: pd.DataFrame, windows: List[int] = None) -> Dict[int, pd.DataFrame]:
        windows = windows or [5, 10, 15, 20, 50]
        rps_dfs = {}
        
        for w in windows:
            cum_ret = (1 + hist_ret_df).rolling(w).apply(np.prod, raw=True) - 1
            rps_dfs[w] = cum_ret.rank(axis=1, pct=True) * 100
        
        return rps_dfs

    @staticmethod
    def detect_breakout(rps_dfs: Dict[int, pd.DataFrame], turn_gap: int = 5) -> Tuple[pd.Series, pd.Series]:
        bk1 = rps_dfs[5] > 90
        bk2 = rps_dfs[10] > 90
        bk3 = rps_dfs[15] > 90
        bk4 = rps_dfs[20] > 90
        
        cond1 = bk1 & bk2 & bk3
        cond2 = bk1 & bk2 & bk4
        cond3 = bk1 & bk3 & bk4
        cond4 = bk2 & bk3 & bk4
        
        first_breakout_matrix = cond1 | cond2 | cond3 | cond4
        
        gaps = pd.Series(np.inf, index=rps_dfs[5].columns)
        for code in rps_dfs[5].columns:
            true_indices = np.where(first_breakout_matrix[code])[0]
            if len(true_indices) > 0:
                last_t = true_indices[-1]
                today_idx = len(first_breakout_matrix) - 1
                gaps[code] = today_idx - last_t
        
        isturn_series = gaps <= turn_gap
        return isturn_series, gaps

    @staticmethod
    def filter_new_listings(stocks: List[Dict], end_date: str) -> List[Dict]:
        end_date_dt = datetime.strptime(end_date, '%Y-%m-%d')
        return [
            s for s in stocks 
            if (end_date_dt - datetime.strptime(s['list_date'], '%Y-%m-%d')).days >= 365
        ]

    @staticmethod
    def apply_ma200_filter(
        sector_codes: List[str],
        ind_to_stocks: Dict[str, List[str]],
        listed_over_1y_set: set,
        stock_caps: pd.Series,
        start_date: str,
        end_date: str,
        tushare_client
    ) -> List[str]:
        final_sectors = []
        trend_days_needed = 240
        
        for code in sector_codes:
            try:
                sector_stocks = [s for s in ind_to_stocks.get(code, []) if s in listed_over_1y_set]
                if not sector_stocks:
                    continue
                
                df_trend = tushare_client.get_daily(sector_stocks, start_date, end_date)
                if df_trend.empty:
                    continue
                
                close_matrix = df_trend.pivot(index='trade_date', columns='ts_code', values='close').ffill().bfill()
                daily_ret = close_matrix.pct_change().iloc[1:]
                
                s_caps = stock_caps.reindex(sector_stocks).fillna(0)
                sum_caps = s_caps.sum()
                if sum_caps <= 0:
                    continue
                
                s_weights = s_caps / sum_caps
                valid_cols = [c for c in s_weights.index if c in daily_ret.columns]
                if not valid_cols:
                    continue
                
                s_weights = s_weights.reindex(valid_cols)
                s_weights = s_weights / s_weights.sum()
                
                sector_ret = daily_ret[valid_cols].dot(s_weights)
                sector_index = pd.Series(100.0, index=close_matrix.index)
                sector_index.iloc[1:] = 100.0 * (1 + sector_ret).cumprod()
                
                ma200 = sector_index.rolling(200).mean()
                ma200_diff = ma200.diff()
                rising_days = (ma200_diff.tail(40) > 0).sum()
                
                current_close = sector_index.iloc[-1]
                current_ma200 = ma200.iloc[-1]
                is_above_ma200 = current_close > current_ma200
                
                if rising_days >= 30 and is_above_ma200:
                    final_sectors.append(code)
                    
            except Exception:
                continue
        
        return final_sectors

    @staticmethod
    def select_hot_sectors(
        hist_ret_df: pd.DataFrame,
        hist_money_df: pd.DataFrame,
        rps_dfs: Dict[int, pd.DataFrame],
        isturn_series: pd.Series,
        current_enhanced_sectors: Optional[List[str]] = None
    ) -> Tuple[List[str], List[str]]:
        today_ret = hist_ret_df.iloc[-1]
        today_money = hist_money_df.iloc[-1]
        
        top25_by_ret = today_ret.sort_values(ascending=False).head(25).index
        top10_by_vol = today_money.loc[top25_by_ret].sort_values(ascending=False).head(10).index
        
        added_sectors = []
        for code in top10_by_vol:
            current_rps = [rps_dfs[w].iloc[-1][code] for w in [5, 10, 15, 20, 50]]
            above_96_count = sum(1 for val in current_rps if val > 96)
            if above_96_count >= 2 and isturn_series.get(code, False):
                added_sectors.append(code)
        
        current_set = set(current_enhanced_sectors or [])
        exited_sectors = []
        
        for code in current_set:
            if code in rps_dfs[5].columns:
                current_rps = [rps_dfs[w].iloc[-1][code] for w in [5, 10, 15, 20, 50]]
                if all(val < 80 for val in current_rps):
                    exited_sectors.append(code)
        
        updated_sectors = (current_set - set(exited_sectors)) | set(added_sectors)
        return list(updated_sectors), exited_sectors
