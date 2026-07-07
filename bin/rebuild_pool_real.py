#!/usr/bin/env python3
"""
候选池重建工具 - 真实算法版本
使用真实的选股算法计算，支持：
- 跳过非交易日
- 并行处理
- 批量写入
- 批次处理
"""

import sqlite3
import datetime
import sys
import os
from concurrent.futures import ThreadPoolExecutor, as_completed
import time

DB_PATH = '/Users/lin/dev/KlineTrain/lib/data/database/kline_trainer.db'

CONDITION_TABLES = {
    'allTimeHigh': 'pool_all_time_high',
    'allTimeLow': 'pool_all_time_low',
    'yearHigh': 'pool_year_high',
    'yearLow': 'pool_year_low',
    'day200High': 'pool_day200_high',
    'day200Low': 'pool_day200_low',
    'return30dTop': 'pool_return_30d_top',
    'return15dTop': 'pool_return_15d_top',
    'loss30dTop': 'pool_loss_30d_top',
    'loss15dTop': 'pool_loss_15d_top',
    'limitUp': 'pool_limit_up',
    'limitDown': 'pool_limit_down',
    'consecutiveLimitUp': 'pool_consecutive_limit_up',
    'consecutiveLimitDown': 'pool_consecutive_limit_down',
    'volumePriceUp': 'pool_volume_price_up',
    'upTrend': 'pool_up_trend',
    'downTrend': 'pool_down_trend',
    'random': 'pool_random',
}

CREATE_TABLE_SQL = '''
CREATE TABLE IF NOT EXISTS {table_name} (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    symbol TEXT NOT NULL,
    market_code TEXT NOT NULL,
    symbol_name TEXT NOT NULL,
    valid_start_date TEXT NOT NULL,
    valid_end_date TEXT NOT NULL,
    snapshot_open REAL NOT NULL,
    snapshot_close REAL NOT NULL,
    created_at TEXT,
    UNIQUE(symbol, valid_start_date)
)
'''

# ============================================================================
# 选股算法 SQL 实现
# ============================================================================

def get_trading_days(conn, limit=252):
    """获取交易日列表（跳过非交易日）"""
    cursor = conn.execute('''
        SELECT DISTINCT trade_date 
        FROM kline_data 
        WHERE period = 'day' 
        ORDER BY trade_date DESC 
        LIMIT ?
    ''', (limit,))
    return [row[0] for row in cursor.fetchall()]

def get_prev_trading_day(conn, current_date):
    """获取前一个交易日"""
    cursor = conn.execute('''
        SELECT MAX(trade_date) 
        FROM kline_data 
        WHERE period = 'day' AND trade_date < ?
    ''', (current_date,))
    result = cursor.fetchone()
    return result[0] if result else None

def get_nth_trading_day_before(conn, current_date, n):
    """获取 N 个交易日前的日期"""
    cursor = conn.execute('''
        SELECT trade_date 
        FROM kline_data 
        WHERE period = 'day' AND trade_date <= ?
        ORDER BY trade_date DESC 
        LIMIT ?
    ''', (current_date, n + 1))
    rows = cursor.fetchall()
    if len(rows) > n:
        return rows[n][0]
    return rows[-1][0] if rows else None

# ============================================================================
# 算法1: 涨停 - close = high
# ============================================================================
def check_limit_up(conn, trade_date):
    """涨停: close = high"""
    cursor = conn.execute('''
        SELECT symbol, market_code, open, close
        FROM kline_data 
        WHERE period = 'day' AND trade_date = ?
          AND ABS(close - high) < 0.0001
    ''', (trade_date,))
    return cursor.fetchall()

# ============================================================================
# 算法2: 跌停 - close = low
# ============================================================================
def check_limit_down(conn, trade_date):
    """跌停: close = low"""
    cursor = conn.execute('''
        SELECT symbol, market_code, open, close
        FROM kline_data 
        WHERE period = 'day' AND trade_date = ?
          AND ABS(close - low) < 0.0001
    ''', (trade_date,))
    return cursor.fetchall()

# ============================================================================
# 算法3: 连板 - 连续2天涨停
# ============================================================================
def check_consecutive_limit_up(conn, trade_date):
    """连板: 连续2天涨停"""
    prev_date = get_prev_trading_day(conn, trade_date)
    if not prev_date:
        return []
    
    cursor = conn.execute('''
        SELECT k1.symbol, k1.market_code, k1.open, k1.close
        FROM kline_data k1
        INNER JOIN kline_data k2 ON k1.symbol = k2.symbol 
          AND k2.period = 'day' AND k2.trade_date = ?
        WHERE k1.period = 'day' AND k1.trade_date = ?
          AND ABS(k1.close - k1.high) < 0.0001
          AND ABS(k2.close - k2.high) < 0.0001
    ''', (prev_date, trade_date,))
    return cursor.fetchall()

# ============================================================================
# 法4: 连续跌停 - 连续2天跌停
# ============================================================================
def check_consecutive_limit_down(conn, trade_date):
    """连续跌停: 连续2天跌停"""
    prev_date = get_prev_trading_day(conn, trade_date)
    if not prev_date:
        return []
    
    cursor = conn.execute('''
        SELECT k1.symbol, k1.market_code, k1.open, k1.close
        FROM kline_data k1
        INNER JOIN kline_data k2 ON k1.symbol = k2.symbol 
          AND k2.period = 'day' AND k2.trade_date = ?
        WHERE k1.period = 'day' AND k1.trade_date = ?
          AND ABS(k1.close - k1.low) < 0.0001
          AND ABS(k2.close - k2.low) < 0.0001
    ''', (prev_date, trade_date,))
    return cursor.fetchall()

# ============================================================================
# 算法5: 量价齐升 - 成交量>5% AND 股价>2%
# ============================================================================
def check_volume_price_up(conn, trade_date):
    """量价齐升: 成交量涨幅>5% AND 股价涨幅>2%"""
    prev_date = get_prev_trading_day(conn, trade_date)
    if not prev_date:
        return []
    
    cursor = conn.execute('''
        SELECT k1.symbol, k1.market_code, k1.open, k1.close
        FROM kline_data k1
        INNER JOIN kline_data k2 ON k1.symbol = k2.symbol 
          AND k2.period = 'day' AND k2.trade_date = ?
          AND k2.close > 0 AND k2.volume > 0
        WHERE k1.period = 'day' AND k1.trade_date = ?
          AND k1.volume > k2.volume * 1.05
          AND k1.close > k2.close * 1.02
    ''', (prev_date, trade_date,))
    return cursor.fetchall()

# ============================================================================
# 算法6: 历史新高 - close = MAX(历史所有)
# ============================================================================
def check_all_time_high(conn, trade_date):
    """历史新高: close = MAX(历史所有)"""
    cursor = conn.execute('''
        SELECT k1.symbol, k1.market_code, k1.open, k1.close
        FROM kline_data k1
        INNER JOIN (
            SELECT symbol, MAX(close) as max_close
            FROM kline_data 
            WHERE period = 'day' AND trade_date <= ?
            GROUP BY symbol
        ) k2 ON k1.symbol = k2.symbol AND ABS(k1.close - k2.max_close) < 0.0001
        WHERE k1.period = 'day' AND k1.trade_date = ?
    ''', (trade_date, trade_date,))
    return cursor.fetchall()

# ============================================================================
# 法7: 历史新低 - close = MIN(历史所有)
# ============================================================================
def check_all_time_low(conn, trade_date):
    """历史新低: close = MIN(历史所有)"""
    cursor = conn.execute('''
        SELECT k1.symbol, k1.market_code, k1.open, k1.close
        FROM kline_data k1
        INNER JOIN (
            SELECT symbol, MIN(close) as min_close
            FROM kline_data 
            WHERE period = 'day' AND trade_date <= ?
            GROUP BY symbol
        ) k2 ON k1.symbol = k2.symbol AND ABS(k1.close - k2.min_close) < 0.0001
        WHERE k1.period = 'day' AND k1.trade_date = ?
    ''', (trade_date, trade_date,))
    return cursor.fetchall()

# ============================================================================
# 算法8: 一年新高 - close = MAX(252天)
# ============================================================================
def check_year_high(conn, trade_date):
    """一年新高: close = MAX(252交易日)"""
    start_date = get_nth_trading_day_before(conn, trade_date, 252)
    
    cursor = conn.execute('''
        SELECT k1.symbol, k1.market_code, k1.open, k1.close
        FROM kline_data k1
        INNER JOIN (
            SELECT symbol, MAX(close) as max_close
            FROM kline_data 
            WHERE period = 'day' AND trade_date >= ? AND trade_date <= ?
            GROUP BY symbol
        ) k2 ON k1.symbol = k2.symbol AND ABS(k1.close - k2.max_close) < 0.0001
        WHERE k1.period = 'day' AND k1.trade_date = ?
    ''', (start_date, trade_date, trade_date,))
    return cursor.fetchall()

# ============================================================================
# 算法9: 一年新低 - close = MIN(252天)
# ============================================================================
def check_year_low(conn, trade_date):
    """一年新低: close = MIN(252交易日)"""
    start_date = get_nth_trading_day_before(conn, trade_date, 252)
    
    cursor = conn.execute('''
        SELECT k1.symbol, k1.market_code, k1.open, k1.close
        FROM kline_data k1
        INNER JOIN (
            SELECT symbol, MIN(close) as min_close
            FROM kline_data 
            WHERE period = 'day' AND trade_date >= ? AND trade_date <= ?
            GROUP BY symbol
        ) k2 ON k1.symbol = k2.symbol AND ABS(k1.close - k2.min_close) < 0.0001
        WHERE k1.period = 'day' AND k1.trade_date = ?
    ''', (start_date, trade_date, trade_date,))
    return cursor.fetchall()

# ============================================================================
# 算法10: 200日新高 - close = MAX(200天)
# ============================================================================
def check_200day_high(conn, trade_date):
    """200日新高: close = MAX(200交易日)"""
    start_date = get_nth_trading_day_before(conn, trade_date, 200)
    
    cursor = conn.execute('''
        SELECT k1.symbol, k1.market_code, k1.open, k1.close
        FROM kline_data k1
        INNER JOIN (
            SELECT symbol, MAX(close) as max_close
            FROM kline_data 
            WHERE period = 'day' AND trade_date >= ? AND trade_date <= ?
            GROUP BY symbol
        ) k2 ON k1.symbol = k2.symbol AND ABS(k1.close - k2.max_close) < 0.0001
        WHERE k1.period = 'day' AND k1.trade_date = ?
    ''', (start_date, trade_date, trade_date,))
    return cursor.fetchall()

# ============================================================================
# 算法11: 200日新低 - close = MIN(200天)
# ============================================================================
def check_200day_low(conn, trade_date):
    """200日新低: close = MIN(200交易日)"""
    start_date = get_nth_trading_day_before(conn, trade_date, 200)
    
    cursor = conn.execute('''
        SELECT k1.symbol, k1.market_code, k1.open, k1.close
        FROM kline_data k1
        INNER JOIN (
            SELECT symbol, MIN(close) as min_close
            FROM kline_data 
            WHERE period = 'day' AND trade_date >= ? AND trade_date <= ?
            GROUP BY symbol
        ) k2 ON k1.symbol = k2.symbol AND ABS(k1.close - k2.min_close) < 0.0001
        WHERE k1.period = 'day' AND k1.trade_date = ?
    ''', (start_date, trade_date, trade_date,))
    return cursor.fetchall()

# ============================================================================
# 算法12: 30日涨幅前50%
# ============================================================================
def check_return_30d_top(conn, trade_date):
    """30日涨幅前50%"""
    start_date = get_nth_trading_day_before(conn, trade_date, 30)
    
    # 计算所有股票的30日涨幅
    cursor = conn.execute('''
        WITH stock_returns AS (
            SELECT 
                k1.symbol,
                k1.market_code,
                k1.open,
                k1.close,
                (k1.close / k2.close - 1) * 100 AS return_30d
            FROM kline_data k1
            INNER JOIN kline_data k2 ON k1.symbol = k2.symbol 
              AND k2.period = 'day' AND k2.trade_date = ?
              AND k2.close > 0
            WHERE k1.period = 'day' AND k1.trade_date = ?
        ),
        ranked AS (
            SELECT 
                symbol, market_code, open, close, return_30d,
                COUNT(*) OVER () as total_count
            FROM stock_returns
            ORDER BY return_30d DESC
        )
        SELECT symbol, market_code, open, close
        FROM ranked
        LIMIT (SELECT CAST(COUNT(*) * 0.5 AS INTEGER) FROM stock_returns)
    ''', (start_date, trade_date,))
    return cursor.fetchall()

# ============================================================================
# 算法13: 15日涨幅前50%
# ============================================================================
def check_return_15d_top(conn, trade_date):
    """15日涨幅前50%"""
    start_date = get_nth_trading_day_before(conn, trade_date, 15)
    
    cursor = conn.execute('''
        WITH stock_returns AS (
            SELECT 
                k1.symbol,
                k1.market_code,
                k1.open,
                k1.close,
                (k1.close / k2.close - 1) * 100 AS return_15d
            FROM kline_data k1
            INNER JOIN kline_data k2 ON k1.symbol = k2.symbol 
              AND k2.period = 'day' AND k2.trade_date = ?
              AND k2.close > 0
            WHERE k1.period = 'day' AND k1.trade_date = ?
        )
        SELECT symbol, market_code, open, close
        FROM stock_returns
        ORDER BY return_15d DESC
        LIMIT (SELECT CAST(COUNT(*) * 0.5 AS INTEGER) FROM stock_returns)
    ''', (start_date, trade_date,))
    return cursor.fetchall()

# ============================================================================
# 算法14: 30日跌幅前50%
# ============================================================================
def check_loss_30d_top(conn, trade_date):
    """30日跌幅前50%"""
    start_date = get_nth_trading_day_before(conn, trade_date, 30)
    
    cursor = conn.execute('''
        WITH stock_returns AS (
            SELECT 
                k1.symbol,
                k1.market_code,
                k1.open,
                k1.close,
                (1 - k1.close / k2.close) * 100 AS loss_30d
            FROM kline_data k1
            INNER JOIN kline_data k2 ON k1.symbol = k2.symbol 
              AND k2.period = 'day' AND k2.trade_date = ?
              AND k2.close > 0
            WHERE k1.period = 'day' AND k1.trade_date = ?
        )
        SELECT symbol, market_code, open, close
        FROM stock_returns
        ORDER BY loss_30d DESC
        LIMIT (SELECT CAST(COUNT(*) * 0.5 AS INTEGER) FROM stock_returns)
    ''', (start_date, trade_date,))
    return cursor.fetchall()

# ============================================================================
# 算法15: 15日跌幅前50%
# ============================================================================
def check_loss_15d_top(conn, trade_date):
    """15日跌幅前50%"""
    start_date = get_nth_trading_day_before(conn, trade_date, 15)
    
    cursor = conn.execute('''
        WITH stock_returns AS (
            SELECT 
                k1.symbol,
                k1.market_code,
                k1.open,
                k1.close,
                (1 - k1.close / k2.close) * 100 AS loss_15d
            FROM kline_data k1
            INNER JOIN kline_data k2 ON k1.symbol = k2.symbol 
              AND k2.period = 'day' AND k2.trade_date = ?
              AND k2.close > 0
            WHERE k1.period = 'day' AND k1.trade_date = ?
        )
        SELECT symbol, market_code, open, close
        FROM stock_returns
        ORDER BY loss_15d DESC
        LIMIT (SELECT CAST(COUNT(*) * 0.5 AS INTEGER) FROM stock_returns)
    ''', (start_date, trade_date,))
    return cursor.fetchall()

# ============================================================================
# 算法16: 上升趋势 - 均线多头排列
# ============================================================================
def check_up_trend(conn, trade_date):
    """上升趋势: MA10>MA20>MA50 且均线向上"""
    prev_date = get_prev_trading_day(conn, trade_date)
    if not prev_date:
        return []
    
    # 简化版本：使用子查询计算均线
    cursor = conn.execute('''
        WITH ma_data AS (
            SELECT 
                symbol,
                trade_date,
                close,
                (SELECT AVG(close) FROM kline_data k2 
                 WHERE k2.symbol = k1.symbol AND k2.period = 'day' 
                 AND k2.trade_date <= k1.trade_date 
                 ORDER BY k2.trade_date DESC LIMIT 10) as ma10,
                (SELECT AVG(close) FROM kline_data k2 
                 WHERE k2.symbol = k1.symbol AND k2.period = 'day' 
                 AND k2.trade_date <= k1.trade_date 
                 ORDER BY k2.trade_date DESC LIMIT 20) as ma20,
                (SELECT AVG(close) FROM kline_data k2 
                 WHERE k2.symbol = k1.symbol AND k2.period = 'day' 
                 AND k2.trade_date <= k1.trade_date 
                 ORDER BY k2.trade_date DESC LIMIT 50) as ma50
            FROM kline_data k1
            WHERE period = 'day' AND trade_date = ?
        ),
        prev_ma AS (
            SELECT 
                symbol,
                (SELECT AVG(close) FROM kline_data k2 
                 WHERE k2.symbol = k1.symbol AND k2.period = 'day' 
                 AND k2.trade_date <= k1.trade_date 
                 ORDER BY k2.trade_date DESC LIMIT 10) as ma10_prev,
                (SELECT AVG(close) FROM kline_data k2 
                 WHERE k2.symbol = k1.symbol AND k2.period = 'day' 
                 AND k2.trade_date <= k1.trade_date 
                 ORDER BY k2.trade_date DESC LIMIT 20) as ma20_prev,
                (SELECT AVG(close) FROM kline_data k2 
                 WHERE k2.symbol = k1.symbol AND k2.period = 'day' 
                 AND k2.trade_date <= k1.trade_date 
                 ORDER BY k2.trade_date DESC LIMIT 50) as ma50_prev
            FROM kline_data k1
            WHERE period = 'day' AND trade_date = ?
        )
        SELECT m.symbol, m.market_code, m.open, m.close
        FROM ma_data m
        INNER JOIN prev_ma p ON m.symbol = p.symbol
        WHERE m.ma10 > m.ma20 AND m.ma20 > m.ma50
          AND m.ma10 > p.ma10_prev
          AND m.ma20 > p.ma20_prev
          AND m.ma50 > p.ma50_prev
    ''', (trade_date, prev_date,))
    return cursor.fetchall()

# ============================================================================
# 算法17: 下降趋势 - 均线空头排列
# ============================================================================
def check_down_trend(conn, trade_date):
    """下降趋势: MA10<MA20<MA50 且均线向下"""
    prev_date = get_prev_trading_day(conn, trade_date)
    if not prev_date:
        return []
    
    cursor = conn.execute('''
        WITH ma_data AS (
            SELECT 
                symbol,
                trade_date,
                market_code,
                open,
                close,
                (SELECT AVG(close) FROM kline_data k2 
                 WHERE k2.symbol = k1.symbol AND k2.period = 'day' 
                 AND k2.trade_date <= k1.trade_date 
                 ORDER BY k2.trade_date DESC LIMIT 10) as ma10,
                (SELECT AVG(close) FROM kline_data k2 
                 WHERE k2.symbol = k1.symbol AND k2.period = 'day' 
                 AND k2.trade_date <= k1.trade_date 
                 ORDER BY k2.trade_date DESC LIMIT 20) as ma20,
                (SELECT AVG(close) FROM kline_data k2 
                 WHERE k2.symbol = k1.symbol AND k2.period = 'day' 
                 AND k2.trade_date <= k1.trade_date 
                 ORDER BY k2.trade_date DESC LIMIT 50) as ma50
            FROM kline_data k1
            WHERE period = 'day' AND trade_date = ?
        ),
        prev_ma AS (
            SELECT 
                symbol,
                (SELECT AVG(close) FROM kline_data k2 
                 WHERE k2.symbol = k1.symbol AND k2.period = 'day' 
                 AND k2.trade_date <= k1.trade_date 
                 ORDER BY k2.trade_date DESC LIMIT 10) as ma10_prev,
                (SELECT AVG(close) FROM kline_data k2 
                 WHERE k2.symbol = k1.symbol AND k2.period = 'day' 
                 AND k2.trade_date <= k1.trade_date 
                 ORDER BY k2.trade_date DESC LIMIT 20) as ma20_prev,
                (SELECT AVG(close) FROM kline_data k2 
                 WHERE k2.symbol = k1.symbol AND k2.period = 'day' 
                 AND k2.trade_date <= k1.trade_date 
                 ORDER BY k2.trade_date DESC LIMIT 50) as ma50_prev
            FROM kline_data k1
            WHERE period = 'day' AND trade_date = ?
        )
        SELECT m.symbol, m.market_code, m.open, m.close
        FROM ma_data m
        INNER JOIN prev_ma p ON m.symbol = p.symbol
        WHERE m.ma10 < m.ma20 AND m.ma20 < m.ma50
          AND m.ma10 < p.ma10_prev
          AND m.ma20 < p.ma20_prev
          AND m.ma50 < p.ma50_prev
    ''', (trade_date, prev_date,))
    return cursor.fetchall()

# ============================================================================
# 算法18: 随机 - 所有活跃股票
# ============================================================================
def check_random(conn, trade_date):
    """随机: 所有活跃股票"""
    cursor = conn.execute('''
        SELECT k.symbol, k.market_code, k.open, k.close
        FROM kline_data k
        INNER JOIN symbols s ON k.symbol = s.symbol AND s.enabled = 1
        WHERE k.period = 'day' AND k.trade_date = ?
    ''', (trade_date,))
    return cursor.fetchall()

# ============================================================================
# 算法映射
# ============================================================================
ALGORITHM_MAP = {
    'limitUp': check_limit_up,
    'limitDown': check_limit_down,
    'consecutiveLimitUp': check_consecutive_limit_up,
    'consecutiveLimitDown': check_consecutive_limit_down,
    'volumePriceUp': check_volume_price_up,
    'allTimeHigh': check_all_time_high,
    'allTimeLow': check_all_time_low,
    'yearHigh': check_year_high,
    'yearLow': check_year_low,
    'day200High': check_200day_high,
    'day200Low': check_200day_low,
    'return30dTop': check_return_30d_top,
    'return15dTop': check_return_15d_top,
    'loss30dTop': check_loss_30d_top,
    'loss15dTop': check_loss_15d_top,
    'upTrend': check_up_trend,
    'downTrend': check_down_trend,
    'random': check_random,
}

# ============================================================================
# 批量写入
# ============================================================================
def batch_insert(conn, table_name, records, trade_date):
    """批量写入记录"""
    if not records:
        return 0
    
    today = datetime.datetime.now().strftime('%Y-%m-%d')
    batch_size = 500
    total = 0
    
    for i in range(0, len(records), batch_size):
        batch = records[i:i + batch_size]
        placeholders = ', '.join(['(?, ?, ?, ?, ?, ?, ?, ?)'] * len(batch))
        flat_records = []
        for r in batch:
            flat_records.extend([
                r[0],  # symbol
                r[1],  # market_code
                r[0],  # symbol_name (用 symbol)
                trade_date,
                trade_date,
                r[2] if len(r) > 2 else 0.0,  # open
                r[3] if len(r) > 3 else 0.0,  # close
                today
            ])
        
        conn.execute(f'''
            INSERT OR REPLACE INTO {table_name}
            (symbol, market_code, symbol_name, valid_start_date, valid_end_date, 
             snapshot_open, snapshot_close, created_at)
            VALUES {placeholders}
        ''', flat_records)
        total += len(batch)
    
    return total

# ============================================================================
# 重建单个条件
# ============================================================================
def rebuild_condition(db_path, condition_name, table_name, trading_days):
    """重建单个条件的候选池（并行处理用）"""
    conn = sqlite3.connect(db_path)
    conn.execute('PRAGMA journal_mode = WAL')
    
    try:
        # 清空表
        conn.execute(f'DELETE FROM {table_name}')
        
        algorithm = ALGORITHM_MAP.get(condition_name)
        if not algorithm:
            return 0
        
        total = 0
        for trade_date in trading_days:
            try:
                results = algorithm(conn, trade_date)
                count = batch_insert(conn, table_name, results, trade_date)
                total += count
            except Exception as e:
                print(f'    ⚠️ {condition_name} @ {trade_date}: {e}')
        
        conn.commit()
        return total
    finally:
        conn.close()

# ============================================================================
# 主函数
# ============================================================================
def main():
    print('🔄 候选池重建工具 - 真实算法版本')
    print('================================')
    
    if not os.path.exists(DB_PATH):
        print(f'❌ 数据库文件不存在: {DB_PATH}')
        sys.exit(1)
    
    print(f'📁 数据库路径: {DB_PATH}')
    
    conn = sqlite3.connect(DB_PATH)
    conn.execute('PRAGMA journal_mode = WAL')
    
    try:
        # 创建表
        print('\n📦 创建候选池表...')
        for name, table in CONDITION_TABLES.items():
            conn.execute(CREATE_TABLE_SQL.format(table_name=table))
        conn.commit()
        print('  ✅ 18 张表已创建')
        
        # 获取交易日（跳过非交易日）
        print('\n📅 获取交易日列表...')
        trading_days = get_trading_days(conn, 252)
        print(f'  找到 {len(trading_days)} 个交易日')
        
        # 重建前统计
        print('\n📊 重建前候选池统计:')
        total_before = 0
        for name, table in CONDITION_TABLES.items():
            cursor = conn.execute(f'SELECT COUNT(*) FROM {table}')
            count = cursor.fetchone()[0]
            total_before += count
        print(f'  总计: {total_before} 条')
        
        # 并行重建所有条件（SQLite不支持多线程写入，改为串行）
        print('\n🚀 开始重建候选池...')
        start_time = time.time()
        
        results = {}
        for i, (name, table) in enumerate(CONDITION_TABLES.items(), 1):
            try:
                count = rebuild_condition(DB_PATH, name, table, trading_days)
                results[name] = count
                print(f'  [{i}/{len(CONDITION_TABLES)}] ✅ {name}: {count} 条')
            except Exception as e:
                print(f'  [{i}/{len(CONDITION_TABLES)}] ❌ {name}: {e}')
                results[name] = 0
        
        elapsed = int(time.time() - start_time)
        print(f'\n✅ 重建完成 (耗时: {elapsed}秒)')
        
        # 重建后统计
        print('\n📊 重建后候选池统计:')
        total_after = 0
        for name, table in CONDITION_TABLES.items():
            cursor = conn.execute(f'SELECT COUNT(*) FROM {table}')
            count = cursor.fetchone()[0]
            unique_cursor = conn.execute(f'SELECT COUNT(DISTINCT symbol) FROM {table}')
            unique_count = unique_cursor.fetchone()[0]
            print(f'  {name}: {count} 条, {unique_count} 只股票')
            total_after += count
        print(f'  总计: {total_after} 条')
        
    except Exception as e:
        print(f'\n❌ 重建失败: {e}')
        import traceback
        traceback.print_exc()
        sys.exit(1)
    finally:
        conn.close()

if __name__ == '__main__':
    main()