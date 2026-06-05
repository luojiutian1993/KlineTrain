#!/usr/bin/env python3
"""
CR-004 数据库回归测试脚本

目的：
    统计本地 SQLite 数据库中满足 K线数据量 ≥ AppConstants.minKlineDataDays (483) 天的股票数量，
    验证 CR-004 调整后（minKlineDataDays: 210 → 483）候选池仍有充足股票可选。

验证标准：
    1. 满足 ≥ 483 天的股票数 ≥ 20（与 StockCandidatePoolService.minSize 一致）
    2. 满足 ≥ 483 天的股票数 < 20 时，输出警告（需要同步更多数据）

用法：
    python3 scripts/check_qualified_stocks.py
    python3 scripts/check_qualified_stocks.py --db path/to/db
    python3 scripts/check_qualified_stocks.py --threshold 483

退出码：
    0 - 满足要求
    1 - 满足要求的股票不足
    2 - 数据库无 kline_data 表
"""

import argparse
import os
import sqlite3
import sys
from pathlib import Path


# 默认数据库路径（与 import_database_data.py 保持一致）
DEFAULT_DB_PATH = 'lib/data/database/kline_trainer.db'

# CR-004: 3 段式数据加载 = 33 指标预热 + 300 历史背景 + 150 训练周期 = 483
DEFAULT_THRESHOLD = 483

# 候选池最小容量（与 StockCandidatePoolService.minSize 一致）
MIN_POOL_SIZE = 20


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description='统计数据库中满足 K线数据量 ≥ N 天的股票数量（CR-004 回归测试）',
    )
    parser.add_argument(
        '--db',
        default=DEFAULT_DB_PATH,
        help=f'SQLite 数据库路径（默认：{DEFAULT_DB_PATH}）',
    )
    parser.add_argument(
        '--threshold',
        type=int,
        default=DEFAULT_THRESHOLD,
        help=f'最少需要的日线数据天数（默认：{DEFAULT_THRESHOLD}）',
    )
    parser.add_argument(
        '--min-pool-size',
        type=int,
        default=MIN_POOL_SIZE,
        help=f'候选池最小容量（默认：{MIN_POOL_SIZE}）',
    )
    return parser.parse_args()


def table_exists(conn: sqlite3.Connection, table_name: str) -> bool:
    """检查数据库表是否存在"""
    cur = conn.execute(
        "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
        (table_name,),
    )
    return cur.fetchone() is not None


def count_qualified_stocks(
    conn: sqlite3.Connection,
    threshold: int,
) -> int:
    """统计满足 ≥ threshold 天的日线数据的不同 (symbol, market_code) 组合数"""
    cur = conn.execute(
        '''
        SELECT COUNT(*) AS cnt
        FROM (
            SELECT symbol, market_code
            FROM kline_data
            WHERE period = 'day'
            GROUP BY symbol, market_code
            HAVING COUNT(*) >= ?
        )
        ''',
        (threshold,),
    )
    row = cur.fetchone()
    return int(row[0]) if row else 0


def count_total_symbols(conn: sqlite3.Connection) -> int:
    """统计数据库中所有不同股票数（不限制数据量）"""
    cur = conn.execute(
        '''
        SELECT COUNT(DISTINCT symbol) AS cnt
        FROM kline_data
        WHERE period = 'day'
        ''',
    )
    row = cur.fetchone()
    return int(row[0]) if row else 0


def print_distribution(conn: sqlite3.Connection, threshold: int) -> None:
    """打印数据量分布（debug 友好）"""
    print('\n📊 K线数据量分布:')
    cur = conn.execute(
        '''
        SELECT
            CASE
                WHEN cnt >= 1000 THEN '≥1000 天'
                WHEN cnt >= 750  THEN '750~999 天'
                WHEN cnt >= 500  THEN '500~749 天'
                WHEN cnt >= 300  THEN '300~499 天'
                WHEN cnt >= 200  THEN '200~299 天'
                ELSE                  '<200 天'
            END AS bucket,
            COUNT(*) AS stock_count
        FROM (
            SELECT symbol, market_code, COUNT(*) AS cnt
            FROM kline_data
            WHERE period = 'day'
            GROUP BY symbol, market_code
        )
        GROUP BY bucket
        ORDER BY MIN(cnt) DESC
        ''',
    )
    for bucket, stock_count in cur.fetchall():
        print(f'   {bucket:<12} {stock_count:>5} 只股票')


def main() -> int:
    args = parse_args()

    db_path = Path(args.db)
    if not db_path.exists():
        print(f'❌ 数据库文件不存在：{db_path.absolute()}', file=sys.stderr)
        print(f'   请先运行数据导入：python3 scripts/import_database_data.py', file=sys.stderr)
        return 2

    print(f'🔍 CR-004 数据库回归测试')
    print(f'   数据库: {db_path.absolute()}')
    print(f'   阈值:   {args.threshold} 天 (AppConstants.minKlineDataDays)')
    print(f'   最小候选池容量: {args.min_pool_size}')

    conn = sqlite3.connect(str(db_path))
    try:
        if not table_exists(conn, 'kline_data'):
            print('❌ 数据库无 kline_data 表，请先导入数据', file=sys.stderr)
            return 2

        total = count_total_symbols(conn)
        qualified = count_qualified_stocks(conn, args.threshold)

        print(f'\n📈 统计结果:')
        print(f'   数据库总股票数:           {total} 只')
        print(f'   满足 ≥ {args.threshold} 天的股票: {qualified} 只')
        print(f'   覆盖率:                   {(qualified/total*100 if total else 0):.1f}%')

        print_distribution(conn, args.threshold)

        print(f'\n🎯 验收:')
        if qualified >= args.min_pool_size:
            print(f'   ✅ 满足要求：候选池容量 ({qualified} ≥ {args.min_pool_size})')
            return 0
        else:
            print(f'   ⚠️  不满足：候选池容量 ({qualified} < {args.min_pool_size})')
            print(f'   建议：')
            print(f'   1. 同步更多历史数据：python3 scripts/import_stock_data.py')
            print(f'   2. 或降低阈值：CR-004 调整前为 210 天')
            return 1
    finally:
        conn.close()


if __name__ == '__main__':
    sys.exit(main())
