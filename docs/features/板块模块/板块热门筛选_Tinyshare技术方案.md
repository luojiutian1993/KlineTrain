# 股票热门板块筛选 — Tinyshare 技术实现方案

> **文档版本**: v2.2
> **创建日期**: 2026-07-12
> **最后更新**: 2026-07-14
> **作者**: Lin
> **需求ID**: REQ-060
> **需求版本**: 板块热门筛选_完整需求.md v2.2
> **状态**: ✅ 已评审
> **关联测试文档**: `板块热门筛选_测试文档.md v1.0`
> **关联任务规划**: `板块热门筛选_任务规划.md v1.0`

---

## 1. 设计概要

### 1.1 功能描述

基于 Tinyshare API（兼容 Tushare Pro），完整复现聚宽原版算法的热门板块筛选功能，包括：
- 申万三级行业 + 概念板块数据获取
- 流通市值加权收益率计算
- 多周期 RPS 计算（5/10/15/20/50日）
- 三线翻红突破信号检测
- BARSSINCEN 首次突破检测
- MA200 趋势过滤（可选）
- 入口/退出筛选机制

### 1.2 架构方案

采用 **Python 后端服务 + Flutter 前端** 的混合架构：

```
┌─────────────────────────────────────────────────────────────────┐
│                      整体架构                                   │
├─────────────────────────────────────────────────────────────────┤
│  Flutter App                                                   │
│    ├── SectorScreen（热门板块筛选页面）                         │
│    ├── SectorProvider（Riverpod 状态管理）                     │
│    └── TinyshareApiService（HTTP API 客户端）                  │
│            │                                                   │
│            ▼ HTTP REST API                                     │
│  Python 后端服务（FastAPI）                                     │
│    ├── TinyshareClient（Tinyshare SDK 封装）                   │
│    ├── SectorCalculator（算法核心：RPS/突破/筛选）             │
│    ├── CacheManager（多级缓存）                                │
│    └── API Routes（REST 接口）                                 │
│            │                                                   │
│            ▼ tinyshare API                                     │
│  Tinyshare 云端（兼容 Tushare Pro）                             │
└─────────────────────────────────────────────────────────────────┘
```

### 1.3 新增文件清单

```
backend/                                    ← 新增后端服务目录
├── main.py                                 ← FastAPI 入口
├── config.py                               ← 配置文件（Tinyshare 授权码）
├── requirements.txt                        ← Python 依赖
├── tushare_client.py                       ← Tinyshare API 封装（兼容命名）
├── sector_calculator.py                    ← 板块算法核心
├── cache_manager.py                        ← 缓存管理
├── api/
│   ├── __init__.py
│   ├── trading_days.py                     ← 交易日接口
│   ├── sectors.py                          ← 板块接口
│   ├── stocks.py                           ← 股票数据接口
│   └── hot_sectors.py                      ← 热门板块核心接口
└── utils/
    ├── __init__.py
    ├── code_converter.py                   ← 股票代码格式转换
    └── date_utils.py                       ← 日期工具

lib/features/sector/                        ← 新增/修改前端模块
├── hot_sector_screen.dart                  ← 热门板块筛选页面（新增）
├── sector_providers.dart                   ← 状态管理（修改）
├── tushare_api_service.dart                ← HTTP API 客户端（新增）
└── widgets/
    ├── hot_sector_card.dart                ← 热门板块卡片（修改）
    ├── rps_display.dart                    ← RPS 值展示（新增）
    └── breakout_tag.dart                   ← 突破信号标签（新增）

lib/data/models/
└── hot_sector_model.dart                   ← 热门板块数据模型（新增）

assets/data/
└── requirements.txt                        ← 添加 tushare 依赖
```

---

## 2. Python 后端服务

### 2.1 环境配置

**文件**: `backend/requirements.txt`

```txt
fastapi>=0.115.0
uvicorn>=0.32.0
tinyshare>=0.1.0
pandas>=2.0.0
numpy>=1.24.0
python-multipart>=0.0.12
cachetools>=5.3.0
python-dotenv>=1.0.0
sqlite3
concurrent.futures
```

**文件**: `backend/.env`

```env
TUSHARE_TOKEN=AQ6vr126lt1Fh9Ibn5Igj6dt8xjX7Ri8ye55fcpAn7k1oM9vu0C0tPC6f2bcb5bd
API_HOST=0.0.0.0
API_PORT=8000
CACHE_TTL_HOURS=24
```

### 2.2 Tinyshare API 封装

**文件**: `backend/tushare_client.py`（兼容命名，内部使用 tinyshare）

```python
import os
import tinyshare as ts
import pandas as pd
from typing import List, Optional
from datetime import datetime, timedelta
import concurrent.futures

class TushareClient:
    def __init__(self, token: str = None):
        self.token = token or os.getenv('TUSHARE_TOKEN') or 'AQ6vr126lt1Fh9Ibn5Igj6dt8xjX7Ri8ye55fcpAn7k1oM9vu0C0tPC6f2bcb5bd'
        ts.set_token(self.token)
        self.pro = ts.pro_api()
        self.last_call_time = 0
        self.min_interval = 0.5
        self._executor = concurrent.futures.ThreadPoolExecutor(max_workers=10)

    def get_trade_days(self, end_date: str, count: int = 66) -> List[str]:
        start_date = (datetime.strptime(end_date, '%Y-%m-%d') - 
                     timedelta(days=count * 2)).strftime('%Y%m%d')
        end_date_fmt = end_date.replace('-', '')
        
        df = self.pro.trade_cal(
            start_date=start_date,
            end_date=end_date_fmt,
            is_open='1'
        )
        
        if df is None or df.empty:
            return []
        
        df = df.sort_values('cal_date')
        return df['cal_date'].tail(count).tolist()

    def get_sw_industries(self, level: str = 'L2') -> pd.DataFrame:
        df = self.pro.index_classify(
            level=level,
            src='SW'
        )
        return df if df is not None else pd.DataFrame()

    def get_concept_list(self) -> pd.DataFrame:
        df = self.pro.concept_list()
        return df if df is not None else pd.DataFrame()

    def get_index_member(self, index_code: str, date: str = None) -> pd.DataFrame:
        df = self.pro.index_member(
            index_code=index_code,
            trade_date=date.replace('-', '') if date else None
        )
        return df if df is not None else pd.DataFrame()

    def get_concept_detail(self, concept_id: str) -> pd.DataFrame:
        df = self.pro.concept_detail(
            id=concept_id
        )
        return df if df is not None else pd.DataFrame()

    def get_stock_basic(self) -> pd.DataFrame:
        df = self.pro.stock_basic(
            list_status='L'
        )
        return df if df is not None else pd.DataFrame()

    def get_daily_basic(self, trade_date: str) -> pd.DataFrame:
        df = self.pro.daily_basic(
            trade_date=trade_date.replace('-', ''),
            fields='ts_code,circ_mv'
        )
        return df if df is not None else pd.DataFrame()

    def get_daily(self, ts_codes: List[str], start_date: str, end_date: str) -> pd.DataFrame:
        all_dfs = []
        batch_size = 100
        
        for i in range(0, len(ts_codes), batch_size):
            batch = ts_codes[i:i+batch_size]
            ts_code_str = ','.join(batch)
            
            df = self.pro.daily(
                ts_code=ts_code_str,
                start_date=start_date.replace('-', ''),
                end_date=end_date.replace('-', ''),
                fields='ts_code,trade_date,close,amount'
            )
            
            if df is not None and not df.empty:
                all_dfs.append(df)
        
        return pd.concat(all_dfs, ignore_index=True) if all_dfs else pd.DataFrame()
```

### 2.3 板块算法核心

**文件**: `backend/sector_calculator.py`

```python
import numpy as np
import pandas as pd
from datetime import datetime
from typing import List, Dict, Tuple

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
```

### 2.4 缓存管理

**文件**: `backend/cache_manager.py`（SQLite 持久化缓存）

```python
import sqlite3
import json
from datetime import datetime, timedelta
import os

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
            cursor.execute('CREATE INDEX IF NOT EXISTS idx_cache_key ON cache_data(key)')
            cursor.execute('CREATE INDEX IF NOT EXISTS idx_cache_created ON cache_data(created_at)')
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
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            cursor.execute('''
                INSERT OR REPLACE INTO cache_data (key, value, created_at)
                VALUES (?, ?, ?)
            ''', (key, json.dumps(value), datetime.now().isoformat()))
            conn.commit()

    def get_industries(self, key: str):
        return self._get(f"industry_{key}")
    
    def set_industries(self, key: str, value):
        self._set(f"industry_{key}", value)
    
    def get_concepts(self, key: str):
        return self._get(f"concept_{key}")
    
    def set_concepts(self, key: str, value):
        self._set(f"concept_{key}", value)
    
    def get_members(self, key: str):
        return self._get(f"member_{key}")
    
    def set_members(self, key: str, value):
        self._set(f"member_{key}", value)
    
    def get_stocks(self, key: str):
        return self._get(f"stock_{key}")
    
    def set_stocks(self, key: str, value):
        self._set(f"stock_{key}", value)
    
    def get_kline(self, key: str):
        return self._get(f"kline_{key}")
    
    def set_kline(self, key: str, value):
        self._set(f"kline_{key}", value)
    
    def get_hot_sectors(self, key: str):
        return self._get(f"hot_sectors_{key}")
    
    def set_hot_sectors(self, key: str, value):
        self._set(f"hot_sectors_{key}", value)
```

### 2.5 API 路由

**文件**: `backend/api/hot_sectors.py`

```python
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import List, Optional
import numpy as np
import pandas as pd
import json

router = APIRouter(prefix="/api/sectors", tags=["sectors"])

class HotSectorsRequest(BaseModel):
    target_date: str
    turn_gap: int = 5
    enable_ma200_filter: bool = True
    include_concept: bool = False

class HotSectorsResponse(BaseModel):
    success: bool
    data: Optional[dict] = None
    error: Optional[str] = None

@router.post("/hot", response_model=HotSectorsResponse)
async def calculate_hot_sectors(request: HotSectorsRequest):
    from backend.main import tushare_client, cache_manager, sector_calculator
    
    cache_key = f"hot_sectors_{request.target_date}_{request.turn_gap}_{request.enable_ma200_filter}_{request.include_concept}"
    cached_result = cache_manager.get_hot_sectors(cache_key)
    if cached_result:
        return HotSectorsResponse(success=True, data=cached_result)
    
    try:
        trade_days = tushare_client.get_trade_days(request.target_date, count=66)
        if len(trade_days) < 66:
            raise HTTPException(status_code=400, detail="历史交易日不足66天")
        
        real_target_date = trade_days[-1]
        start_date = trade_days[0]
        
        sw_df = cache_manager.get_industries("sw_l2")
        if sw_df is None:
            sw_df = tushare_client.get_sw_industries(level='L2')
            cache_manager.set_industries("sw_l2", sw_df)
        
        concept_df = None
        if request.include_concept:
            concept_df = cache_manager.get_concepts("concepts")
            if concept_df is None:
                concept_df = tushare_client.get_concept_list()
                cache_manager.set_concepts("concepts", concept_df)
        
        combined_df = pd.concat([sw_df[['index_code', 'industry_name']], 
                               concept_df[['id', 'concept_name']].rename(columns={'id': 'index_code', 'concept_name': 'industry_name'})]) \
            if concept_df is not None else sw_df[['index_code', 'industry_name']]
        combined_df = combined_df[~combined_df.index.duplicated(keep='first')]
        
        ind_to_stocks = {}
        all_stocks_set = set()
        
        for code in sw_df['index_code']:
            members = cache_manager.get_members(f"sw_{code}")
            if members is None:
                members = tushare_client.get_index_member(code)
                cache_manager.set_members(f"sw_{code}", members)
            
            if not members.empty:
                stocks = members['con_code'].tolist()
                ind_to_stocks[code] = stocks
                all_stocks_set.update(stocks)
        
        if request.include_concept and concept_df is not None:
            for code in concept_df['id']:
                members = cache_manager.get_members(f"concept_{code}")
                if members is None:
                    members = tushare_client.get_concept_detail(code)
                    cache_manager.set_members(f"concept_{code}", members)
                
                if not members.empty:
                    stocks = members['con_code'].tolist()
                    ind_to_stocks[code] = stocks
                    all_stocks_set.update(stocks)
        
        all_stocks_list = list(all_stocks_set)
        
        stock_basic = cache_manager.get_stocks("all_stocks")
        if stock_basic is None:
            stock_basic = tushare_client.get_stock_basic()
            cache_manager.set_stocks("all_stocks", stock_basic)
        
        stock_basic['list_date'] = pd.to_datetime(stock_basic['list_date'])
        target_date_dt = pd.to_datetime(real_target_date)
        listed_over_1y = stock_basic[
            (target_date_dt - stock_basic['list_date']).dt.days > 365
        ]['ts_code'].tolist()
        listed_over_1y_set = set(listed_over_1y)
        
        all_stocks_list = list(set(all_stocks_list) & listed_over_1y_set)
        
        daily_basic = tushare_client.get_daily_basic(real_target_date)
        stock_caps = daily_basic.set_index('ts_code')['circ_mv'].reindex(all_stocks_list).fillna(0)
        
        kline_key = f"kline_{start_date}_{real_target_date}"
        df_price = cache_manager.get_kline(kline_key)
        if df_price is None:
            df_price = tushare_client.get_daily(all_stocks_list, start_date, real_target_date)
            cache_manager.set_kline(kline_key, df_price)
        
        if df_price.empty:
            return HotSectorsResponse(success=True, data={"hot_sectors": [], "exited_sectors": [], "total_sectors_analyzed": 0})
        
        close_matrix = df_price.pivot(index='trade_date', columns='ts_code', values='close').ffill().bfill()
        money_matrix = df_price.pivot(index='trade_date', columns='ts_code', values='amount').fillna(0)
        
        daily_ret_matrix = close_matrix.pct_change().iloc[1:]
        money_matrix = money_matrix.loc[daily_ret_matrix.index]
        
        all_sector_codes = list(ind_to_stocks.keys())
        hist_ret_df = pd.DataFrame(index=daily_ret_matrix.index, columns=all_sector_codes)
        hist_money_df = pd.DataFrame(index=money_matrix.index, columns=all_sector_codes)
        
        for code, stocks in ind_to_stocks.items():
            valid_s = [s for s in stocks if s in daily_ret_matrix.columns]
            if valid_s:
                industry_caps = stock_caps.reindex(valid_s).fillna(0)
                sum_caps = industry_caps.sum()
                
                if sum_caps > 0:
                    weights = industry_caps / sum_caps
                    hist_ret_df[code] = daily_ret_matrix[valid_s].fillna(0).dot(weights)
                else:
                    hist_ret_df[code] = 0.0
                
                hist_money_df[code] = money_matrix[valid_s].sum(axis=1)
        
        hist_ret_df = hist_ret_df.fillna(0)
        hist_money_df = hist_money_df.fillna(0)
        
        rps_dfs = sector_calculator.calculate_rps(hist_ret_df)
        isturn_series, gaps = sector_calculator.detect_breakout(rps_dfs, turn_gap=request.turn_gap)
        
        updated_sectors, exited_sectors = sector_calculator.select_hot_sectors(
            hist_ret_df, hist_money_df, rps_dfs, isturn_series
        )
        
        if request.enable_ma200_filter and updated_sectors:
            trend_trade_days = tushare_client.get_trade_days(request.target_date, count=240)
            if len(trend_trade_days) >= 240:
                trend_start_date = trend_trade_days[0]
                updated_sectors = sector_calculator.apply_ma200_filter(
                    updated_sectors, ind_to_stocks, listed_over_1y_set,
                    stock_caps, trend_start_date, real_target_date, tushare_client
                )
        
        hot_sectors_result = []
        for code in updated_sectors:
            name = combined_df.loc[combined_df['index_code'] == code, 'industry_name'].values[0] if code in combined_df['index_code'].values else "未知"
            stocks = [s for s in ind_to_stocks.get(code, []) if s in listed_over_1y_set]
            
            rps_values = {}
            for w in [5, 10, 15, 20, 50]:
                if code in rps_dfs[w].columns:
                    rps_values[str(w)] = round(float(rps_dfs[w].iloc[-1][code]), 2)
            
            today_return = round(float(hist_ret_df.iloc[-1][code]) * 100, 2) if code in hist_ret_df.columns else 0
            is_breakout = bool(isturn_series.get(code, False))
            breakout_days = int(gaps.get(code, np.inf))
            
            stock_returns = []
            for s in stocks[:5]:
                if s in daily_ret_matrix.columns:
                    ret = daily_ret_matrix[s].iloc[-1] * 100
                    stock_returns.append({"ts_code": s, "return": round(float(ret), 2)})
            
            stock_returns.sort(key=lambda x: x["return"], reverse=True)
            top_stocks_info = []
            for sr in stock_returns[:3]:
                stock_name = stock_basic.loc[stock_basic['ts_code'] == sr['ts_code'], 'name'].values
                stock_name = stock_name[0] if len(stock_name) > 0 else sr['ts_code']
                top_stocks_info.append({
                    "ts_code": sr['ts_code'],
                    "name": stock_name,
                    "return": sr["return"]
                })
            
            hot_sectors_result.append({
                "code": code,
                "name": name,
                "stock_count": len(stocks),
                "today_return": today_return,
                "rps_values": rps_values,
                "is_breakout": is_breakout,
                "breakout_days_ago": breakout_days,
                "top_stocks": top_stocks_info
            })
        
        result = {
            "target_date": real_target_date,
            "hot_sectors": hot_sectors_result,
            "exited_sectors": exited_sectors,
            "total_sectors_analyzed": len(all_sector_codes)
        }
        
        cache_manager.set_hot_sectors(cache_key, result)
        
        return HotSectorsResponse(success=True, data=result)
    
    except Exception as e:
        return HotSectorsResponse(success=False, error=str(e))
```

#### 2.5.8 批量获取热门板块（新增）

```python
class HotSectorsBatchRequest(BaseModel):
    target_date: str
    days: int = 1
    turn_gap: int = 5
    enable_ma200_filter: bool = True
    include_concept: bool = False

class HotSectorsBatchResponse(BaseModel):
    success: bool
    data: Optional[dict] = None
    error: Optional[str] = None

@router.post("/hot/batch", response_model=HotSectorsBatchResponse)
async def calculate_hot_sectors_batch(request: HotSectorsBatchRequest):
    from app.dependencies import tushare_client, cache_manager, sector_calculator
    
    cache_key = f"hot_sectors_batch_{request.target_date}_{request.days}_{request.turn_gap}_{request.enable_ma200_filter}_{request.include_concept}"
    cached_result = cache_manager.get_hot_sectors(cache_key)
    if cached_result:
        return HotSectorsBatchResponse(success=True, data=cached_result)
    
    try:
        trade_days = tushare_client.get_trade_days(request.target_date, count=request.days + 66)
        
        if len(trade_days) < request.days:
            return HotSectorsBatchResponse(success=False, error=f"历史交易日不足{request.days}天")
        
        target_dates = trade_days[-request.days:]
        
        import asyncio
        from concurrent.futures import ThreadPoolExecutor
        
        def fetch_single_date(date):
            cache_key_single = f"hot_sectors_{date}_{request.turn_gap}_{request.enable_ma200_filter}_{request.include_concept}"
            cached = cache_manager.get_hot_sectors(cache_key_single)
            if cached:
                return date, cached
            
            trade_days_single = tushare_client.get_trade_days(date, count=66)
            if len(trade_days_single) < 66:
                return date, None
            
            real_target_date = trade_days_single[-1]
            start_date = trade_days_single[0]
            
            sw_df = cache_manager.get_industries("sw_l2")
            if sw_df is None:
                sw_df = tushare_client.get_sw_industries(level='L2')
                cache_manager.set_industries("sw_l2", sw_df)
            
            if sw_df.empty:
                return date, None
            
            concept_df = None
            if request.include_concept:
                concept_df = cache_manager.get_concepts("concepts")
                if concept_df is None:
                    concept_df = tushare_client.get_concept_list()
                    cache_manager.set_concepts("concepts", concept_df)
            
            combined_df = sw_df[['index_code', 'industry_name']].copy()
            if concept_df is not None and not concept_df.empty:
                concept_part = concept_df[['id', 'concept_name']].rename(columns={'id': 'index_code', 'concept_name': 'industry_name'})
                combined_df = pd.concat([combined_df, concept_part], ignore_index=True)
            
            ind_to_stocks = {}
            all_stocks_set = set()
            
            sw_codes = sw_df['index_code'].tolist()
            cached_members = {}
            uncached_sw = []
            
            for code in sw_codes:
                members = cache_manager.get_members(f"sw_{code}")
                if members is not None and not members.empty:
                    cached_members[code] = members
                else:
                    uncached_sw.append(code)
            
            if uncached_sw:
                batch_results = tushare_client.get_index_members_batch(uncached_sw)
                for code, df in batch_results.items():
                    if df is not None and not df.empty:
                        cached_members[code] = df
                        cache_manager.set_members(f"sw_{code}", df)
            
            for code in sw_codes:
                if code in cached_members and not cached_members[code].empty:
                    stocks = cached_members[code]['con_code'].tolist()
                    ind_to_stocks[code] = stocks
                    all_stocks_set.update(stocks)
            
            if request.include_concept and concept_df is not None and not concept_df.empty:
                for code in concept_df['id']:
                    members = cache_manager.get_members(f"concept_{code}")
                    if members is None:
                        members = tushare_client.get_concept_detail(code)
                        cache_manager.set_members(f"concept_{code}", members)
                    
                    if members is not None and not members.empty:
                        stocks = members['con_code'].tolist()
                        ind_to_stocks[code] = stocks
                        all_stocks_set.update(stocks)
            
            if not ind_to_stocks:
                return date, None
            
            all_stocks_list = list(all_stocks_set)
            
            stock_basic = cache_manager.get_stocks("all_stocks")
            if stock_basic is None:
                stock_basic = tushare_client.get_stock_basic()
                cache_manager.set_stocks("all_stocks", stock_basic)
            
            if stock_basic.empty:
                return date, None
            
            stock_basic['list_date'] = pd.to_datetime(stock_basic['list_date'])
            target_date_dt = pd.to_datetime(real_target_date)
            listed_over_1y = stock_basic[
                (target_date_dt - stock_basic['list_date']).dt.days > 365
            ]['ts_code'].tolist()
            listed_over_1y_set = set(listed_over_1y)
            
            all_stocks_list = list(set(all_stocks_list) & listed_over_1y_set)
            
            if not all_stocks_list:
                return date, None
            
            daily_basic = tushare_client.get_daily_basic(real_target_date)
            stock_caps = daily_basic.set_index('ts_code')['circ_mv'].reindex(all_stocks_list).fillna(0)
            
            kline_key = f"kline_{start_date}_{real_target_date}"
            df_price = cache_manager.get_kline(kline_key)
            if df_price is None:
                df_price = tushare_client.get_daily(all_stocks_list, start_date, real_target_date)
                cache_manager.set_kline(kline_key, df_price)
            
            if df_price.empty:
                return date, None
            
            close_matrix = df_price.pivot(index='trade_date', columns='ts_code', values='close').ffill().bfill()
            money_matrix = df_price.pivot(index='trade_date', columns='ts_code', values='amount').fillna(0)
            
            daily_ret_matrix = close_matrix.pct_change().iloc[1:]
            money_matrix = money_matrix.loc[daily_ret_matrix.index]
            
            all_sector_codes = list(ind_to_stocks.keys())
            hist_ret_df = pd.DataFrame(index=daily_ret_matrix.index, columns=all_sector_codes)
            hist_money_df = pd.DataFrame(index=money_matrix.index, columns=all_sector_codes)
            
            for code, stocks in ind_to_stocks.items():
                valid_s = [s for s in stocks if s in daily_ret_matrix.columns]
                if valid_s:
                    industry_caps = stock_caps.reindex(valid_s).fillna(0)
                    sum_caps = industry_caps.sum()
                    
                    if sum_caps > 0:
                        weights = industry_caps / sum_caps
                        hist_ret_df[code] = daily_ret_matrix[valid_s].fillna(0).dot(weights)
                    else:
                        hist_ret_df[code] = 0.0
                    
                    hist_money_df[code] = money_matrix[valid_s].sum(axis=1)
            
            hist_ret_df = hist_ret_df.fillna(0)
            hist_money_df = hist_money_df.fillna(0)
            
            rps_dfs = sector_calculator.calculate_rps(hist_ret_df)
            isturn_series, gaps = sector_calculator.detect_breakout(rps_dfs, turn_gap=request.turn_gap)
            
            updated_sectors, exited_sectors = sector_calculator.select_hot_sectors(
                hist_ret_df, hist_money_df, rps_dfs, isturn_series
            )
            
            if request.enable_ma200_filter and updated_sectors:
                trend_trade_days = tushare_client.get_trade_days(date, count=240)
                if len(trend_trade_days) >= 240:
                    trend_start_date = trend_trade_days[0]
                    updated_sectors = sector_calculator.apply_ma200_filter(
                        updated_sectors, ind_to_stocks, listed_over_1y_set,
                        stock_caps, trend_start_date, real_target_date, tushare_client
                    )
            
            hot_sectors_result = []
            for code in updated_sectors:
                name = combined_df.loc[combined_df['index_code'] == code, 'industry_name'].values[0] if code in combined_df['index_code'].values else "未知"
                stocks = [s for s in ind_to_stocks.get(code, []) if s in listed_over_1y_set]
                
                rps_values = {}
                for w in [5, 10, 15, 20, 50]:
                    if code in rps_dfs[w].columns:
                        rps_values[str(w)] = round(float(rps_dfs[w].iloc[-1][code]), 2)
                
                today_return = round(float(hist_ret_df.iloc[-1][code]) * 100, 2) if code in hist_ret_df.columns else 0
                is_breakout = bool(isturn_series.get(code, False))
                breakout_days = int(gaps.get(code, np.inf))
                
                stock_returns = []
                for s in stocks[:5]:
                    if s in daily_ret_matrix.columns:
                        ret = daily_ret_matrix[s].iloc[-1] * 100
                        stock_returns.append({"ts_code": s, "return": round(float(ret), 2)})
                
                stock_returns.sort(key=lambda x: x["return"], reverse=True)
                top_stocks_info = []
                for sr in stock_returns[:3]:
                    stock_name = stock_basic.loc[stock_basic['ts_code'] == sr['ts_code'], 'name'].values
                    stock_name = stock_name[0] if len(stock_name) > 0 else sr['ts_code']
                    top_stocks_info.append({
                        "ts_code": sr['ts_code'],
                        "name": stock_name,
                        "return": sr["return"]
                    })
                
                hot_sectors_result.append({
                    "code": code,
                    "name": name,
                    "stock_count": len(stocks),
                    "today_return": today_return,
                    "rps_values": rps_values,
                    "is_breakout": is_breakout,
                    "breakout_days_ago": breakout_days,
                    "top_stocks": top_stocks_info
                })
            
            result = {
                "target_date": real_target_date,
                "hot_sectors": hot_sectors_result,
                "exited_sectors": exited_sectors,
                "total_sectors_analyzed": len(all_sector_codes)
            }
            
            cache_manager.set_hot_sectors(cache_key_single, result)
            return date, result
        
        with ThreadPoolExecutor(max_workers=min(request.days, 4)) as executor:
            results = list(executor.map(fetch_single_date, target_dates))
        
        sector_history = {}
        for date, result in results:
            if result is not None:
                for sector in result['hot_sectors']:
                    code = sector['code']
                    if code not in sector_history:
                        sector_history[code] = {
                            'first_date': date,
                            'last_date': date,
                            'occurrences': 1,
                            'latest_data': sector
                        }
                    else:
                        sector_history[code]['last_date'] = date
                        sector_history[code]['occurrences'] += 1
                        sector_history[code]['latest_data'] = sector
        
        merged_sectors = []
        for code, data in sector_history.items():
            merged_sector = data['latest_data'].copy()
            merged_sector['first_date'] = data['first_date']
            merged_sector['occurrences'] = data['occurrences']
            merged_sectors.append(merged_sector)
        
        merged_sectors.sort(key=lambda x: x['today_return'], reverse=True)
        
        final_result = {
            "target_date": request.target_date,
            "days": request.days,
            "hot_sectors": merged_sectors,
            "total_sectors_analyzed": len(sector_history),
            "dates_analyzed": [r[0] for r in results if r[1] is not None]
        }
        
        cache_manager.set_hot_sectors(cache_key, final_result)
        
        return HotSectorsBatchResponse(success=True, data=final_result)
    
    except Exception as e:
        return HotSectorsBatchResponse(success=False, error=str(e))
```

### 2.6 主入口

**文件**: `backend/main.py`

```python
from fastapi import FastAPI
from dotenv import load_dotenv
import os

load_dotenv()

from backend.tushare_client import TushareClient
from backend.sector_calculator import SectorCalculator
from backend.cache_manager import CacheManager
from backend.api import trading_days, sectors, stocks, hot_sectors

tushare_client = TushareClient()
sector_calculator = SectorCalculator()
cache_manager = CacheManager(ttl_hours=int(os.getenv('CACHE_TTL_HOURS', '24')))

app = FastAPI(title="股票热门板块筛选服务", version="1.0.0")

app.include_router(trading_days.router)
app.include_router(sectors.router)
app.include_router(stocks.router)
app.include_router(hot_sectors.router)

@app.get("/")
async def root():
    return {"message": "股票热门板块筛选服务"}

@app.get("/health")
async def health():
    return {"status": "healthy"}
```

---

## 3. Flutter 前端集成

### 3.1 数据模型

**文件**: `lib/data/models/hot_sector_model.dart`

```dart
import 'package:json_annotation/json_annotation.dart';

part 'hot_sector_model.g.dart';

@JsonSerializable()
class HotSectorModel {
  final String code;
  final String name;
  final int stockCount;
  final double todayReturn;
  final Map<String, double> rpsValues;
  final bool isBreakout;
  final int breakoutDaysAgo;
  final List<HotSectorStock> topStocks;

  HotSectorModel({
    required this.code,
    required this.name,
    required this.stockCount,
    required this.todayReturn,
    required this.rpsValues,
    required this.isBreakout,
    required this.breakoutDaysAgo,
    required this.topStocks,
  });

  factory HotSectorModel.fromJson(Map<String, dynamic> json) =>
      _$HotSectorModelFromJson(json);

  Map<String, dynamic> toJson() => _$HotSectorModelToJson(this);
}

@JsonSerializable()
class HotSectorStock {
  final String tsCode;
  final String name;
  final double returnRate;

  HotSectorStock({
    required this.tsCode,
    required this.name,
    required this.returnRate,
  });

  factory HotSectorStock.fromJson(Map<String, dynamic> json) =>
      _$HotSectorStockFromJson(json);

  Map<String, dynamic> toJson() => _$HotSectorStockToJson(this);
}

@JsonSerializable()
class HotSectorsResponse {
  final bool success;
  final HotSectorsData? data;
  final String? error;

  HotSectorsResponse({
    required this.success,
    this.data,
    this.error,
  });

  factory HotSectorsResponse.fromJson(Map<String, dynamic> json) =>
      _$HotSectorsResponseFromJson(json);

  Map<String, dynamic> toJson() => _$HotSectorsResponseToJson(this);
}

@JsonSerializable()
class HotSectorsData {
  final String targetDate;
  final List<HotSectorModel> hotSectors;
  final List<String> exitedSectors;
  final int totalSectorsAnalyzed;

  HotSectorsData({
    required this.targetDate,
    required this.hotSectors,
    required this.exitedSectors,
    required this.totalSectorsAnalyzed,
  });

  factory HotSectorsData.fromJson(Map<String, dynamic> json) =>
      _$HotSectorsDataFromJson(json);

  Map<String, dynamic> toJson() => _$HotSectorsDataToJson(this);
}
```

### 3.2 API 客户端

**文件**: `lib/features/sector/tushare_api_service.dart`

```dart
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:kline_trainer/data/models/hot_sector_model.dart';

class TushareApiService {
  static const String baseUrl = 'http://localhost:8000/api';
  
  final Dio _dio = Dio();

  Future<HotSectorsResponse?> fetchHotSectors({
    required String targetDate,
    int turnGap = 5,
    bool enableMa200Filter = true,
    bool includeConcept = false,
  }) async {
    try {
      final response = await _dio.post(
        '$baseUrl/sectors/hot',
        data: {
          'target_date': targetDate,
          'turn_gap': turnGap,
          'enable_ma200_filter': enableMa200Filter,
          'include_concept': includeConcept,
        },
      );

      if (response.statusCode == 200) {
        return HotSectorsResponse.fromJson(response.data);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<List<String>?> fetchTradingDays({
    required String endDate,
    int count = 66,
  }) async {
    try {
      final response = await _dio.get(
        '$baseUrl/trading_days',
        queryParameters: {
          'end_date': endDate,
          'count': count,
        },
      );

      if (response.statusCode == 200) {
        final data = response.data as Map<String, dynamic>;
        if (data['success'] == true) {
          return (data['data'] as List).cast<String>();
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }
}
```

### 3.3 状态管理

**文件**: `lib/providers/sector_providers.dart`（修改）

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/data/models/hot_sector_model.dart';
import 'package:kline_trainer/features/sector/tushare_api_service.dart';

final tushareApiServiceProvider = Provider<TushareApiService>((ref) {
  return TushareApiService();
});

final hotSectorsProvider = FutureProvider.family<HotSectorsData?, HotSectorsParams>(
  (ref, params) async {
    final service = ref.read(tushareApiServiceProvider);
    final response = await service.fetchHotSectors(
      targetDate: params.targetDate,
      turnGap: params.turnGap,
      enableMa200Filter: params.enableMa200Filter,
      includeConcept: params.includeConcept,
    );
    
    if (response?.success == true && response?.data != null) {
      return response!.data!;
    }
    return null;
  },
);

final tradingDaysProvider = FutureProvider.family<List<String>?, TradingDaysParams>(
  (ref, params) async {
    final service = ref.read(tushareApiServiceProvider);
    return await service.fetchTradingDays(
      endDate: params.endDate,
      count: params.count,
    );
  },
);

class HotSectorsParams {
  final String targetDate;
  final int turnGap;
  final bool enableMa200Filter;
  final bool includeConcept;

  HotSectorsParams({
    required this.targetDate,
    this.turnGap = 5,
    this.enableMa200Filter = true,
    this.includeConcept = false,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HotSectorsParams &&
          runtimeType == other.runtimeType &&
          targetDate == other.targetDate &&
          turnGap == other.turnGap &&
          enableMa200Filter == other.enableMa200Filter &&
          includeConcept == other.includeConcept;

  @override
  int get hashCode =>
      targetDate.hashCode ^
      turnGap.hashCode ^
      enableMa200Filter.hashCode ^
      includeConcept.hashCode;
}

class TradingDaysParams {
  final String endDate;
  final int count;

  TradingDaysParams({
    required this.endDate,
    this.count = 66,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TradingDaysParams &&
          runtimeType == other.runtimeType &&
          endDate == other.endDate &&
          count == other.count;

  @override
  int get hashCode => endDate.hashCode ^ count.hashCode;
}
```

### 3.4 热门板块筛选页面

**文件**: `lib/features/sector/hot_sector_screen.dart`

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kline_trainer/data/models/hot_sector_model.dart';
import 'package:kline_trainer/providers/sector_providers.dart';

class HotSectorScreen extends ConsumerStatefulWidget {
  const HotSectorScreen({super.key});

  @override
  ConsumerState<HotSectorScreen> createState() => _HotSectorScreenState();
}

class _HotSectorScreenState extends ConsumerState<HotSectorScreen> {
  String _targetDate = DateTime.now().toIso8601String().split('T')[0];
  bool _includeConcept = false;
  bool _enableMa200Filter = true;
  int _turnGap = 5;

  @override
  Widget build(BuildContext context) {
    final hotSectorsAsync = ref.watch(hotSectorsProvider(
      HotSectorsParams(
        targetDate: _targetDate,
        turnGap: _turnGap,
        enableMa200Filter: _enableMa200Filter,
        includeConcept: _includeConcept,
      ),
    ));

    return Scaffold(
      appBar: AppBar(
        title: const Text('热门板块筛选'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.invalidate(hotSectorsProvider);
            },
          ),
        ],
      ),
      body: hotSectorsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => const Center(child: Text('加载失败')),
        data: (data) {
          if (data == null) {
            return const Center(child: Text('无数据'));
          }
          return _buildContent(data);
        },
      ),
    );
  }

  Widget _buildContent(HotSectorsData data) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDateSelector(),
          const SizedBox(height: 16),
          _buildFilterOptions(),
          const SizedBox(height: 16),
          _buildHotSectors(data.hotSectors),
          if (data.exitedSectors.isNotEmpty) ...[
            const SizedBox(height: 24),
            _buildExitedSectors(data.exitedSectors),
          ],
        ],
      ),
    );
  }

  Widget _buildDateSelector() {
    return Row(
      children: [
        const Text('日期: '),
        Text(_targetDate),
        IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: () {},
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          onPressed: () {},
        ),
      ],
    );
  }

  Widget _buildFilterOptions() {
    return Column(
      children: [
        Row(
          children: [
            Checkbox(
              value: _includeConcept,
              onChanged: (value) {
                setState(() => _includeConcept = value!);
              },
            ),
            const Text('包含概念板块'),
            const SizedBox(width: 16),
            Checkbox(
              value: _enableMa200Filter,
              onChanged: (value) {
                setState(() => _enableMa200Filter = value!);
              },
            ),
            const Text('MA200趋势过滤'),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Text('突破窗口: '),
            SizedBox(
              width: 60,
              child: TextField(
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(border: OutlineInputBorder()),
                initialValue: _turnGap.toString(),
                onChanged: (value) {
                  setState(() => _turnGap = int.tryParse(value) ?? 5);
                },
              ),
            ),
            const Text('天'),
          ],
        ),
      ],
    );
  }

  Widget _buildHotSectors(List<HotSectorModel> sectors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '重点关注板块（共 ${sectors.length} 个）',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ...sectors.map((sector) => _buildSectorCard(sector)).toList(),
      ],
    );
  }

  Widget _buildSectorCard(HotSectorModel sector) {
    final rpsValues = sector.rpsValues;
    final rpsText = rpsValues.entries
        .take(3)
        .map((e) => '${e.key}日: ${e.value}')
        .join(' / ');

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  sector.name,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Text(
                  sector.todayReturn > 0 ? '+${sector.todayReturn}%' : '${sector.todayReturn}%',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: sector.todayReturn >= 0 ? Colors.red : Colors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('RPS: $rpsText'),
            const SizedBox(height: 4),
            Text('成分股: ${sector.stockCount} 只'),
            const SizedBox(height: 8),
            if (sector.topStocks.isNotEmpty)
              Row(
                children: sector.topStocks
                    .map((stock) => Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: Text(
                            '${stock.name} ${stock.returnRate > 0 ? '+' : ''}${stock.returnRate}%',
                            style: TextStyle(
                              fontSize: 12,
                              color: stock.returnRate >= 0 ? Colors.red : Colors.green,
                            ),
                          ),
                        ))
                    .toList(),
              ),
            const SizedBox(height: 8),
            if (sector.isBreakout)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '突破信号: ${sector.breakoutDaysAgo}天前',
                  style: const TextStyle(fontSize: 12, color: Colors.orange),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildExitedSectors(List<String> exited) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '近期退出板块',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: exited.map((code) => Chip(label: Text(code))).toList(),
        ),
      ],
    );
  }
}
```

---

## 4. 数据库设计

### 4.1 新增板块缓存表

**文件**: `lib/data/database/tables/sector_cache_table.dart`

```dart
import 'package:drift/drift.dart';

class SectorCacheTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  
  TextColumn get cacheKey => text().unique()();
  
  TextColumn get cacheData => text()();
  
  TextColumn get periodType => text()();
  
  TextColumn get sectorCode => text()();
  
  TextColumn get sectorName => text()();
  
  IntColumn get stockCount => integer().withDefault(const Constant(0))();
  
  RealColumn get return1m => real().nullable()();
  
  RealColumn get return3m => real().nullable()();
  
  RealColumn get return6m => real().nullable()();
  
  RealColumn get return1y => real().nullable()();
  
  TextColumn get topStocks => text().nullable()();
  
  IntColumn get updatedAt => integer()();
  
  IntColumn get createdAt => integer().withDefault(const Constant(0))();
}
```

---

## 5. 开发任务规划

### Phase 0: 后端服务搭建

| Task | 描述 | 预估工时 |
|------|------|---------|
| T01 | 创建 backend/ 目录结构和配置文件 | 30 分钟 |
| T02 | 实现 TushareClient（API 封装） | 60 分钟 |
| T03 | 实现 SectorCalculator（算法核心） | 120 分钟 |
| T04 | 实现 CacheManager（缓存管理） | 45 分钟 |
| T05 | 实现 API 路由（hot_sectors.py） | 90 分钟 |
| T06 | 测试后端服务（Postman/curl） | 60 分钟 |

### Phase 1: 前端集成

| Task | 描述 | 预估工时 |
|------|------|---------|
| T07 | 创建 HotSectorModel 数据模型 | 30 分钟 |
| T08 | 实现 TushareApiService（HTTP 客户端） | 45 分钟 |
| T09 | 更新 SectorProviders（状态管理） | 45 分钟 |
| T10 | 创建 HotSectorScreen（页面） | 90 分钟 |
| T11 | 创建 RPS 显示组件和突破信号标签 | 45 分钟 |

### Phase 2: 集成与测试

| Task | 描述 | 预估工时 |
|------|------|---------|
| T12 | 后端服务部署到本地/服务器 | 60 分钟 |
| T13 | 前后端联调测试 | 90 分钟 |
| T14 | 性能测试和缓存验证 | 60 分钟 |
| T15 | 错误处理和边界测试 | 45 分钟 |

---

## 6. Tushare 积分成本优化策略

### 6.1 积分消耗优化

| 优化策略 | 说明 | 预期效果 |
|---------|------|---------|
| 批量查询 | `daily()` 接口支持批量 ts_code，减少调用次数 | 减少 80% 调用次数 |
| 缓存复用 | 行业分类/成分股/股票基础信息缓存 24 小时 | 每日节省 ~2,500 积分 |
| 按需加载 | 概念板块默认不查询（用户手动开启） | 节省 ~2,500 积分/天 |
| 增量更新 | 日K线数据只获取增量部分 | 节省 ~1,000 积分/天 |

### 6.2 推荐 Tushare 版本

| 版本 | 每日积分上限 | 适用场景 |
|------|------------|---------|
| 免费版 | 5,000 | 开发测试 |
| 基础版 | 10,000 | 小规模生产 |
| 高级版 | 20,000 | 大规模生产 |

---

## 7. 风险评估与应对

| 风险 | 等级 | 应对措施 |
|------|------|----------|
| Tushare API 积分不足 | **高** | 升级付费版 + 缓存策略 |
| Tushare Token 泄露 | **高** | 后端服务保存 Token，前端不直接访问 |
| 计算耗时过长 | **中** | Python 后端计算，返回结果缓存 |
| 网络延迟 | **中** | 本地缓存降级 + 异步加载 |
| Tushare API 变更 | **低** | 封装层隔离，统一处理接口变更 |

---

## 8. 附录

### 8.1 代码格式转换工具

**文件**: `backend/utils/code_converter.py`

```python
def jq_to_ts_code(jq_code: str) -> str:
    parts = jq_code.split('.')
    if len(parts) == 2:
        ts_suffix = parts[1].replace('XSHG', 'SH').replace('XSHE', 'SZ')
        return f"{parts[0]}.{ts_suffix}"
    return jq_code

def ts_to_flutter_code(ts_code: str) -> str:
    parts = ts_code.split('.')
    if len(parts) == 2:
        return f"{parts[1]}{parts[0]}"
    return ts_code
```

### 8.2 启动命令

```bash
# 后端服务启动
cd backend
pip install -r requirements.txt
uvicorn main:app --host 0.0.0.0 --port 8000 --reload

# 后端服务（生产模式）
uvicorn main:app --host 0.0.0.0 --port 8000 --workers 4
```

### 8.3 环境变量配置

```env
# .env 文件
TUSHARE_TOKEN=your_tushare_token
API_HOST=0.0.0.0
API_PORT=8000
CACHE_TTL_HOURS=24
```

### 8.4 API 文档访问

启动后端服务后，访问 `http://localhost:8000/docs` 查看自动生成的 OpenAPI 文档。