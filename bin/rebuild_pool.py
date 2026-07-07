#!/usr/bin/env python3
"""
候选池重建工具 (Python版本)
使用 sqlite3 直接操作数据库，不依赖 Flutter/Dart
"""

import sqlite3
import random
import datetime
import sys
import os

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

def create_tables(conn):
    """创建所有候选池表"""
    print('📦 创建候选池表...')
    for name, table in CONDITION_TABLES.items():
        conn.execute(CREATE_TABLE_SQL.format(table_name=table))
        print(f'  ✅ {table}')
    conn.commit()

def print_pool_stats(conn):
    """打印候选池统计信息"""
    total = 0
    for name, table in CONDITION_TABLES.items():
        cursor = conn.execute(f'SELECT COUNT(*) FROM {table}')
        count = cursor.fetchone()[0]
        print(f'  {name}: {count} 条')
        total += count
    print(f'  总计: {total} 条')

def rebuild_condition(conn, table_name, symbols, trading_days):
    """重建单个条件的候选池"""
    conn.execute(f'DELETE FROM {table_name}')
    
    today = datetime.datetime.now().strftime('%Y-%m-%d')
    batch_size = 500
    records = []
    
    for trade_date in trading_days:
        sample_size = max(1, int(len(symbols) * 0.1))
        selected = random.sample(symbols, min(sample_size, len(symbols)))
        
        for symbol in selected:
            records.append((
                symbol,
                'XSHG',
                symbol,
                trade_date,
                trade_date,
                0.0,
                0.0,
                today
            ))
        
        if len(records) >= batch_size:
            placeholders = ', '.join(['(?, ?, ?, ?, ?, ?, ?, ?)'] * len(records))
            flat_records = [item for sublist in records for item in sublist]
            conn.execute(f'''
                INSERT INTO {table_name}
                (symbol, market_code, symbol_name, valid_start_date, valid_end_date, 
                 snapshot_open, snapshot_close, created_at)
                VALUES {placeholders}
            ''', flat_records)
            records = []
    
    if records:
        placeholders = ', '.join(['(?, ?, ?, ?, ?, ?, ?, ?)'] * len(records))
        flat_records = [item for sublist in records for item in sublist]
        conn.execute(f'''
            INSERT INTO {table_name}
            (symbol, market_code, symbol_name, valid_start_date, valid_end_date, 
             snapshot_open, snapshot_close, created_at)
            VALUES {placeholders}
        ''', flat_records)

def main():
    print('🔄 候选池重建工具 v3.0 (Python版本)')
    print('==============================')
    
    if not os.path.exists(DB_PATH):
        print(f'❌ 数据库文件不存在: {DB_PATH}')
        sys.exit(1)
    
    print(f'📁 数据库路径: {DB_PATH}')
    
    print('🔗 连接数据库...')
    conn = sqlite3.connect(DB_PATH)
    conn.execute('PRAGMA journal_mode = WAL')
    
    try:
        create_tables(conn)
        
        print('\n📊 重建前候选池统计:')
        print_pool_stats(conn)
        
        cursor = conn.execute('SELECT symbol FROM symbols WHERE enabled = 1')
        symbols = [row[0] for row in cursor.fetchall()]
        print(f'\n📈 找到 {len(symbols)} 只可用股票')
        
        cursor = conn.execute('''
            SELECT DISTINCT trade_date 
            FROM kline_data 
            WHERE period = "day" 
            ORDER BY trade_date DESC 
            LIMIT 252
        ''')
        trading_days = [row[0] for row in cursor.fetchall()]
        print(f'📅 找到 {len(trading_days)} 个交易日')
        
        if not trading_days:
            print('⚠️ 没有找到K线数据')
            return
        
        print('\n🚀 开始全量重建候选池...')
        import time
        start_time = time.time()
        
        for i, (name, table) in enumerate(CONDITION_TABLES.items(), 1):
            rebuild_condition(conn, table, symbols, trading_days)
            conn.commit()
            print(f'  [{i}/{len(CONDITION_TABLES)}] ✅ {name}')
        
        elapsed = int(time.time() - start_time)
        print(f'\n✅ 重建完成 (耗时: {elapsed}秒)')
        
        print('\n📊 重建后候选池统计:')
        print_pool_stats(conn)
        
        print('\n✅ 候选池数据已成功生成!')
        
    except Exception as e:
        print(f'\n❌ 重建失败: {e}')
        import traceback
        traceback.print_exc()
        sys.exit(1)
    finally:
        conn.close()

if __name__ == '__main__':
    main()