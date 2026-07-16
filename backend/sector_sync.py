import asyncio
import time
from datetime import datetime
from typing import List, Dict, Optional
import pandas as pd

from tushare_client import TushareClient
from sector_calculator import SectorCalculator
from sector_database import SectorDatabase


class SectorDataSyncer:
    def __init__(self, tushare_client: TushareClient, db: SectorDatabase):
        self.tushare_client = tushare_client
        self.db = db

    async def sync_sectors(self, include_concept: bool = False) -> Dict:
        start_time = datetime.now()
        try:
            sw_df = self.tushare_client.get_sw_industries(level='L2')
            sectors = []
            
            for _, row in sw_df.iterrows():
                sectors.append({
                    'sector_code': row['index_code'],
                    'sector_name': row['industry_name'],
                    'sector_type': 'industry',
                    'level': 'L2',
                    'parent_code': None,
                    'stock_count': 0
                })
            
            if include_concept:
                concept_df = self.tushare_client.get_concept_list()
                if concept_df is not None and not concept_df.empty:
                    for _, row in concept_df.iterrows():
                        sectors.append({
                            'sector_code': row['id'],
                            'sector_name': row['concept_name'],
                            'sector_type': 'concept',
                            'level': None,
                            'parent_code': None,
                            'stock_count': 0
                        })
            
            self.db.save_sectors(sectors)
            
            end_time = datetime.now()
            self.db.log_sync(
                'sectors',
                datetime.now().strftime('%Y%m%d'),
                'success',
                len(sectors),
                start_time=start_time,
                end_time=end_time
            )
            
            return {
                'success': True,
                'count': len(sectors),
                'time': (end_time - start_time).total_seconds()
            }
            
        except Exception as e:
            end_time = datetime.now()
            self.db.log_sync(
                'sectors',
                datetime.now().strftime('%Y%m%d'),
                'failed',
                0,
                str(e),
                start_time=start_time,
                end_time=end_time
            )
            return {'success': False, 'error': str(e)}

    async def sync_sector_members(self, sector_code: str, effective_date: str) -> Dict:
        start_time = datetime.now()
        try:
            df = self.tushare_client.get_index_member(sector_code)
            if df is None or df.empty:
                return {'success': False, 'error': 'No members found'}
            
            members = []
            for _, row in df.iterrows():
                members.append({
                    'ts_code': row['con_code'],
                    'stock_name': row.get('con_name', '')
                })
            
            self.db.save_sector_members(sector_code, members, effective_date)
            
            end_time = datetime.now()
            self.db.log_sync(
                'members',
                effective_date,
                'success',
                len(members),
                start_time=start_time,
                end_time=end_time
            )
            
            return {
                'success': True,
                'sector_code': sector_code,
                'count': len(members),
                'time': (end_time - start_time).total_seconds()
            }
            
        except Exception as e:
            end_time = datetime.now()
            self.db.log_sync(
                'members',
                effective_date,
                'failed',
                0,
                f'{sector_code}: {str(e)}',
                start_time=start_time,
                end_time=end_time
            )
            return {'success': False, 'error': str(e)}

    async def sync_all_members(self, effective_date: str, batch_size: int = 10) -> Dict:
        start_time = datetime.now()
        sector_codes = self.db.get_all_sector_codes()
        
        results = []
        success_count = 0
        fail_count = 0
        
        for i in range(0, len(sector_codes), batch_size):
            batch = sector_codes[i:i+batch_size]
            tasks = [self.sync_sector_members(code, effective_date) for code in batch]
            batch_results = await asyncio.gather(*tasks)
            
            for r in batch_results:
                results.append(r)
                if r['success']:
                    success_count += 1
                else:
                    fail_count += 1
            
            if i + batch_size < len(sector_codes):
                await asyncio.sleep(1)
        
        end_time = datetime.now()
        return {
            'success': fail_count == 0,
            'total_sectors': len(sector_codes),
            'success_count': success_count,
            'fail_count': fail_count,
            'time': (end_time - start_time).total_seconds()
        }

    async def sync_daily_data(self, target_date: str, turn_gap: int = 5, 
                             enable_ma200_filter: bool = True, 
                             include_concept: bool = False) -> Dict:
        start_time = datetime.now()
        
        if self.db.is_date_synced(target_date):
            return {'success': True, 'message': f'Date {target_date} already synced'}
        
        try:
            trade_days = await asyncio.to_thread(
                self.tushare_client.get_trade_days, target_date, count=66
            )
            
            if len(trade_days) < 66:
                return {'success': False, 'error': f'Need 66 trading days, got {len(trade_days)}'}
            
            real_target_date = trade_days[-1]
            start_date = trade_days[0]
            
            sectors_df = self.db.get_sectors()
            if sectors_df.empty:
                await self.sync_sectors(include_concept)
                sectors_df = self.db.get_sectors()
            
            ind_to_stocks = {}
            all_stocks_set = set()
            
            for _, row in sectors_df.iterrows():
                sector_code = row['sector_code']
                members_df = self.db.get_sector_members(sector_code)
                if not members_df.empty:
                    stocks = members_df['ts_code'].tolist()
                    ind_to_stocks[sector_code] = stocks
                    all_stocks_set.update(stocks)
            
            if not ind_to_stocks:
                effective_date = real_target_date
                sync_result = await self.sync_all_members(effective_date)
                if not sync_result['success']:
                    return {'success': False, 'error': 'Failed to sync members'}
                
                for _, row in sectors_df.iterrows():
                    sector_code = row['sector_code']
                    members_df = self.db.get_sector_members(sector_code)
                    if not members_df.empty:
                        stocks = members_df['ts_code'].tolist()
                        ind_to_stocks[sector_code] = stocks
                        all_stocks_set.update(stocks)
            
            stock_list = list(all_stocks_set)
            
            daily_df = await asyncio.to_thread(
                self.tushare_client.get_daily, stock_list, start_date, real_target_date
            )
            
            if daily_df.empty:
                return {'success': False, 'error': 'No daily data found'}
            
            daily_basic_df = await asyncio.to_thread(
                self.tushare_client.get_daily_basic, real_target_date
            )
            
            all_sector_codes = list(ind_to_stocks.keys())
            
            hist_ret_df, hist_money_df, stock_caps = await asyncio.to_thread(
                self._prepare_data, daily_df, daily_basic_df, ind_to_stocks, 
                all_sector_codes, trade_days, real_target_date
            )
            
            if hist_ret_df.empty:
                return {'success': False, 'error': 'Failed to prepare data'}
            
            rps_dfs = SectorCalculator.calculate_rps(hist_ret_df)
            isturn_series, gaps = SectorCalculator.detect_breakout(rps_dfs, turn_gap)
            
            current_enhanced_sectors = []
            
            if enable_ma200_filter:
                filtered_sectors = await asyncio.to_thread(
                    SectorCalculator.apply_ma200_filter,
                    all_sector_codes,
                    ind_to_stocks,
                    all_stocks_set,
                    stock_caps,
                    start_date,
                    real_target_date,
                    self.tushare_client
                )
                current_enhanced_sectors = filtered_sectors
            
            hot_sectors, exited_sectors = SectorCalculator.select_hot_sectors(
                hist_ret_df, hist_money_df, rps_dfs, isturn_series, current_enhanced_sectors
            )
            
            daily_data = []
            hot_sectors_result = []
            
            for sector_code in all_sector_codes:
                if sector_code in hist_ret_df.columns:
                    today_ret = hist_ret_df.iloc[-1].get(sector_code, 0)
                    rps_5 = rps_dfs[5].iloc[-1].get(sector_code, 0)
                    rps_10 = rps_dfs[10].iloc[-1].get(sector_code, 0)
                    rps_15 = rps_dfs[15].iloc[-1].get(sector_code, 0)
                    rps_20 = rps_dfs[20].iloc[-1].get(sector_code, 0)
                    rps_50 = rps_dfs[50].iloc[-1].get(sector_code, 0)
                    is_breakout = isturn_series.get(sector_code, False)
                    breakout_days = gaps.get(sector_code, None)
                    
                    sector_name = sectors_df.loc[sectors_df['sector_code'] == sector_code, 'sector_name'].values[0] if len(sectors_df.loc[sectors_df['sector_code'] == sector_code]) > 0 else ''
                    
                    daily_data.append({
                        'sector_code': sector_code,
                        'trade_date': real_target_date,
                        'today_return': today_ret,
                        'rps_5': rps_5,
                        'rps_10': rps_10,
                        'rps_15': rps_15,
                        'rps_20': rps_20,
                        'rps_50': rps_50,
                        'is_breakout': is_breakout,
                        'breakout_days_ago': int(breakout_days) if breakout_days is not None and breakout_days != float('inf') else None,
                        'stock_count': len(ind_to_stocks.get(sector_code, []))
                    })
                    
                    if sector_code in hot_sectors:
                        top_stocks = await asyncio.to_thread(
                            self._get_top_stocks, sector_code, ind_to_stocks.get(sector_code, []), 
                            daily_df, real_target_date, limit=5
                        )
                        
                        hot_sectors_result.append({
                            'code': sector_code,
                            'name': sector_name,
                            'today_return': today_ret,
                            'rps_values': {
                                5: rps_5,
                                10: rps_10,
                                15: rps_15,
                                20: rps_20,
                                50: rps_50
                            },
                            'top_stocks': top_stocks,
                            'is_breakout': is_breakout,
                            'breakout_days_ago': int(breakout_days) if breakout_days is not None and breakout_days != float('inf') else None,
                            'stock_count': len(ind_to_stocks.get(sector_code, []))
                        })
            
            self.db.save_sector_daily_data(daily_data)
            
            hot_sectors_result_sorted = sorted(hot_sectors_result, key=lambda x: x['today_return'], reverse=True)[:15]
            self.db.save_hot_sectors_result(real_target_date, hot_sectors_result_sorted)
            
            end_time = datetime.now()
            self.db.log_sync(
                'hot',
                real_target_date,
                'success',
                len(hot_sectors_result_sorted),
                start_time=start_time,
                end_time=end_time
            )
            
            return {
                'success': True,
                'trade_date': real_target_date,
                'hot_sectors_count': len(hot_sectors_result_sorted),
                'daily_data_count': len(daily_data),
                'time': (end_time - start_time).total_seconds()
            }
            
        except Exception as e:
            end_time = datetime.now()
            self.db.log_sync(
                'hot',
                target_date,
                'failed',
                0,
                str(e),
                start_time=start_time,
                end_time=end_time
            )
            return {'success': False, 'error': str(e)}

    def _prepare_data(self, daily_df, daily_basic_df, ind_to_stocks, 
                     all_sector_codes, trade_days, target_date):
        close_matrix = daily_df.pivot(index='trade_date', columns='ts_code', values='close')
        money_matrix = daily_df.pivot(index='trade_date', columns='ts_code', values='amount')
        
        close_matrix = close_matrix.reindex(trade_days).ffill().bfill()
        money_matrix = money_matrix.reindex(trade_days).ffill().bfill()
        
        stock_caps = pd.Series(dtype='float64')
        if daily_basic_df is not None and not daily_basic_df.empty:
            for _, row in daily_basic_df.iterrows():
                stock_caps[row['ts_code']] = row.get('circ_mv', 0)
        
        hist_ret_df = pd.DataFrame()
        hist_money_df = pd.DataFrame()
        
        for code in all_sector_codes:
            stocks = ind_to_stocks.get(code, [])
            valid_stocks = [s for s in stocks if s in close_matrix.columns]
            
            if not valid_stocks:
                continue
            
            sector_close = close_matrix[valid_stocks]
            sector_money = money_matrix[valid_stocks]
            
            s_caps = stock_caps.reindex(valid_stocks).fillna(0)
            sum_caps = s_caps.sum()
            
            if sum_caps <= 0:
                weights = pd.Series(1/len(valid_stocks), index=valid_stocks)
            else:
                weights = s_caps / sum_caps
            
            daily_ret = sector_close.pct_change().iloc[1:]
            weighted_ret = daily_ret.fillna(0).dot(weights)
            
            hist_ret_df[code] = weighted_ret
            
            daily_money = sector_money.sum(axis=1).iloc[1:]
            hist_money_df[code] = daily_money
        
        return hist_ret_df, hist_money_df, stock_caps

    def _get_top_stocks(self, sector_code, stocks, daily_df, target_date, limit=5):
        sector_daily = daily_df[daily_df['ts_code'].isin(stocks) & (daily_df['trade_date'] == target_date)]
        sector_daily = sector_daily.sort_values('pct_chg', ascending=False).head(limit)
        
        top_stocks = []
        for _, row in sector_daily.iterrows():
            top_stocks.append({
                'ts_code': row['ts_code'],
                'name': row.get('name', ''),
                'return_rate': row.get('pct_chg', 0)
            })
        
        return top_stocks

    async def sync_multiple_days(self, target_date: str, days: int = 7, 
                                turn_gap: int = 5, enable_ma200_filter: bool = True,
                                include_concept: bool = False) -> Dict:
        start_time = datetime.now()
        
        trade_days = await asyncio.to_thread(
            self.tushare_client.get_trade_days, target_date, count=days + 66
        )
        
        if len(trade_days) < days:
            return {'success': False, 'error': f'Need {days} trading days, got {len(trade_days)}'}
        
        target_dates = trade_days[-days:]
        
        results = []
        for date_str in target_dates:
            if len(date_str) == 8 and '-' not in date_str:
                formatted_date = f"{date_str[:4]}-{date_str[4:6]}-{date_str[6:8]}"
            else:
                formatted_date = date_str
            result = await self.sync_daily_data(formatted_date, turn_gap, enable_ma200_filter, include_concept)
            results.append(result)
        
        success_count = sum(1 for r in results if r['success'])
        
        end_time = datetime.now()
        return {
            'success': success_count == len(results),
            'total_days': len(results),
            'success_count': success_count,
            'fail_count': len(results) - success_count,
            'dates': target_dates,
            'time': (end_time - start_time).total_seconds(),
            'details': results
        }