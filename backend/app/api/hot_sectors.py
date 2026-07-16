from fastapi import APIRouter
from pydantic import BaseModel
from typing import List, Optional
import numpy as np
import pandas as pd
import time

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
    from app.dependencies import tushare_client, cache_manager, sector_calculator, sector_database
    import json
    
    cache_key = f"hot_sectors_{request.target_date}_{request.turn_gap}_{request.enable_ma200_filter}_{request.include_concept}"
    cached_result = cache_manager.get_hot_sectors(cache_key)
    if cached_result:
        return HotSectorsResponse(success=True, data=cached_result)
    
    try:
        trade_days = await asyncio.wait_for(
            asyncio.to_thread(tushare_client.get_trade_days, request.target_date, count=66),
            timeout=15.0
        )
        if trade_days:
            real_target_date = trade_days[-1]
            
            db_df = sector_database.get_hot_sectors_by_date(real_target_date)
            if not db_df.empty:
                hot_sectors = []
                for _, row in db_df.iterrows():
                    hot_sectors.append({
                        'code': row['sector_code'],
                        'name': row['sector_name'],
                        'stock_count': row.get('stock_count', 0),
                        'today_return': row.get('today_return', 0),
                        'rps_values': json.loads(row.get('rps_values', '{}')) if row.get('rps_values') else {},
                        'is_breakout': row.get('is_breakout', 0) == 1,
                        'breakout_days_ago': row.get('breakout_days_ago'),
                        'top_stocks': json.loads(row.get('top_stocks', '[]')) if row.get('top_stocks') else [],
                        'occurrences': row.get('occurrences', 1),
                        'first_date': row.get('first_date')
                    })
                
                result = {
                    'target_date': real_target_date,
                    'hot_sectors': hot_sectors,
                    'exited_sectors': [],
                    'total_sectors_analyzed': len(sector_database.get_all_sector_codes())
                }
                cache_manager.set_hot_sectors(cache_key, result)
                return HotSectorsResponse(success=True, data=result)
    except:
        pass
    
    try:
        import asyncio
        
        trade_days = await asyncio.wait_for(
            asyncio.to_thread(tushare_client.get_trade_days, request.target_date, count=66),
            timeout=15.0
        )
        
        if len(trade_days) < 66:
            return HotSectorsResponse(success=False, error=f"获取交易日不足，需要66天，实际获取{len(trade_days)}天")
        
        real_target_date = trade_days[-1]
        start_date = trade_days[0]
        
        sw_df = cache_manager.get_industries("sw_l2")
        if sw_df is None:
            sw_df = tushare_client.get_sw_industries(level='L2')
            cache_manager.set_industries("sw_l2", sw_df)
        
        if sw_df.empty:
            return HotSectorsResponse(success=False, error="获取申万行业数据为空")
        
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
        concept_codes = concept_df['id'].tolist() if concept_df is not None and not concept_df.empty else []
        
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
            uncached_concept = []
            for code in concept_codes:
                members = cache_manager.get_members(f"concept_{code}")
                if members is not None and not members.empty:
                    cached_members[code] = members
                else:
                    uncached_concept.append(code)
            
            for code in uncached_concept:
                members = tushare_client.get_concept_detail(code)
                if members is not None and not members.empty:
                    cached_members[code] = members
                    cache_manager.set_members(f"concept_{code}", members)
            
            for code in concept_codes:
                if code in cached_members and not cached_members[code].empty:
                    stocks = cached_members[code]['con_code'].tolist()
                    ind_to_stocks[code] = stocks
                    all_stocks_set.update(stocks)
        
        if not ind_to_stocks:
            return HotSectorsResponse(success=False, error="未能获取任何板块成分股数据")
        
        all_stocks_list = list(all_stocks_set)
        
        stock_basic = cache_manager.get_stocks("all_stocks")
        if stock_basic is None:
            stock_basic = tushare_client.get_stock_basic()
            cache_manager.set_stocks("all_stocks", stock_basic)
        
        if stock_basic.empty:
            return HotSectorsResponse(success=False, error="获取股票基本信息为空")
        
        stock_basic['list_date'] = pd.to_datetime(stock_basic['list_date'])
        target_date_dt = pd.to_datetime(real_target_date)
        listed_over_1y = stock_basic[
            (target_date_dt - stock_basic['list_date']).dt.days > 365
        ]['ts_code'].tolist()
        listed_over_1y_set = set(listed_over_1y)
        
        all_stocks_list = list(set(all_stocks_list) & listed_over_1y_set)
        
        if not all_stocks_list:
            return HotSectorsResponse(success=False, error="没有上市超过一年的股票")
        
        daily_basic = tushare_client.get_daily_basic(real_target_date)
        stock_caps = daily_basic.set_index('ts_code')['circ_mv'].reindex(all_stocks_list).fillna(0)
        
        kline_key = f"kline_{start_date}_{real_target_date}"
        df_price = cache_manager.get_kline(kline_key)
        if df_price is None:
            df_price = tushare_client.get_daily(all_stocks_list, start_date, real_target_date)
            cache_manager.set_kline(kline_key, df_price)
        
        if df_price.empty:
            return HotSectorsResponse(success=False, error="获取日线数据为空")
        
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
        
        hot_sectors_result_sorted = sorted(hot_sectors_result, key=lambda x: x['today_return'], reverse=True)
        result = {
            "target_date": real_target_date,
            "hot_sectors": hot_sectors_result_sorted[:15],
            "exited_sectors": exited_sectors,
            "total_sectors_analyzed": len(all_sector_codes)
        }
        
        cache_manager.set_hot_sectors(cache_key, result)
        
        return HotSectorsResponse(success=True, data=result)
    
    except asyncio.TimeoutError:
        return HotSectorsResponse(success=False, error="API调用超时")
    except Exception as e:
        return HotSectorsResponse(success=False, error=str(e))


class HotSectorsBatchRequest(BaseModel):
    target_date: str
    days: int = 7
    turn_gap: int = 5
    enable_ma200_filter: bool = True
    include_concept: bool = False


class HotSectorsBatchResponse(BaseModel):
    success: bool
    data: Optional[dict] = None
    error: Optional[str] = None


@router.post("/hot/batch", response_model=HotSectorsBatchResponse)
async def calculate_hot_sectors_batch(request: HotSectorsBatchRequest):
    from app.dependencies import tushare_client, cache_manager
    import asyncio
    import json
    import concurrent.futures
    
    cache_key = f"hot_sectors_batch_{request.target_date}_{request.days}_{request.turn_gap}_{request.enable_ma200_filter}_{request.include_concept}"
    cached_result = cache_manager.get_hot_sectors(cache_key)
    if cached_result:
        return HotSectorsBatchResponse(success=True, data=cached_result)
    
    try:
        trade_days = await asyncio.wait_for(
            asyncio.to_thread(tushare_client.get_trade_days, request.target_date, count=request.days + 66),
            timeout=15.0
        )
        
        if len(trade_days) < request.days:
            return HotSectorsBatchResponse(success=False, error=f"获取交易日不足，需要{request.days}天，实际获取{len(trade_days)}天")
        
        target_dates = trade_days[-request.days:]
        
        def format_date(date_str):
            if len(date_str) == 8 and '-' not in date_str:
                return f"{date_str[:4]}-{date_str[4:6]}-{date_str[6:8]}"
            return date_str
        
        def fetch_single_date_sync(date_str):
            formatted_date = format_date(date_str)
            single_cache_key = f"hot_sectors_{formatted_date}_{request.turn_gap}_{request.enable_ma200_filter}_{request.include_concept}"
            cached = cache_manager.get_hot_sectors(single_cache_key)
            
            if cached:
                return (date_str, cached)
            
            import asyncio
            result = asyncio.run(calculate_hot_sectors(
                HotSectorsRequest(
                    target_date=formatted_date,
                    turn_gap=request.turn_gap,
                    enable_ma200_filter=request.enable_ma200_filter,
                    include_concept=request.include_concept
                )
            ))
            if result.success and result.data:
                cache_manager.set_hot_sectors(single_cache_key, result.data)
                return (date_str, result.data)
            else:
                return (date_str, None)
        
        with concurrent.futures.ThreadPoolExecutor(max_workers=3) as executor:
            results = list(executor.map(fetch_single_date_sync, target_dates))
        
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
        for code, history in sector_history.items():
            latest = history['latest_data']
            merged_sectors.append({
                'code': code,
                'name': latest['name'],
                'stock_count': latest['stock_count'],
                'today_return': latest['today_return'],
                'rps_values': latest['rps_values'],
                'is_breakout': latest['is_breakout'],
                'breakout_days_ago': latest['breakout_days_ago'],
                'top_stocks': latest['top_stocks'],
                'first_date': history['first_date'],
                'last_date': history['last_date'],
                'occurrences': history['occurrences']
            })
        
        merged_sectors.sort(key=lambda x: x['today_return'], reverse=True)
        
        exited_sectors_all = []
        for date, result in results:
            if result is not None and 'exited_sectors' in result:
                exited_sectors_all.extend(result['exited_sectors'])
        exited_sectors_all = list(set(exited_sectors_all))
        
        total_analyzed = 0
        for date, result in results:
            if result is not None and 'total_sectors_analyzed' in result:
                total_analyzed = max(total_analyzed, result['total_sectors_analyzed'])
        
        merged_sectors_sorted = sorted(merged_sectors, key=lambda x: x['today_return'], reverse=True)
        batch_result = {
            'target_date': request.target_date,
            'days': request.days,
            'hot_sectors': merged_sectors_sorted[:15],
            'exited_sectors': exited_sectors_all,
            'total_sectors_analyzed': total_analyzed,
            'searched_dates': [r[0] for r in results if r[1] is not None]
        }
        
        cache_manager.set_hot_sectors(cache_key, batch_result)
        
        return HotSectorsBatchResponse(success=True, data=batch_result)
    
    except asyncio.TimeoutError:
        return HotSectorsBatchResponse(success=False, error="API调用超时")
    except Exception as e:
        return HotSectorsBatchResponse(success=False, error=str(e))


class SyncRequest(BaseModel):
    target_date: str = None
    days: int = 3
    turn_gap: int = 5
    enable_ma200_filter: bool = True
    include_concept: bool = False


class SyncResponse(BaseModel):
    success: bool
    message: str = None
    data: Optional[dict] = None
    error: Optional[str] = None


class SyncLogResponse(BaseModel):
    success: bool
    data: Optional[List[dict]] = None
    error: Optional[str] = None


@router.post("/sync", response_model=SyncResponse)
async def sync_sector_data(request: SyncRequest):
    from app.dependencies import tushare_client, sector_database, sector_syncer
    
    try:
        target_date = request.target_date or datetime.now().strftime('%Y-%m-%d')
        
        if request.days == 1:
            result = await sector_syncer.sync_daily_data(
                target_date,
                request.turn_gap,
                request.enable_ma200_filter,
                request.include_concept
            )
        else:
            result = await sector_syncer.sync_multiple_days(
                target_date,
                request.days,
                request.turn_gap,
                request.enable_ma200_filter,
                request.include_concept
            )
        
        if result['success']:
            return SyncResponse(success=True, message="同步成功", data=result)
        else:
            return SyncResponse(success=False, error=result.get('error', '同步失败'))
    
    except Exception as e:
        return SyncResponse(success=False, error=str(e))


@router.get("/sync/logs", response_model=SyncLogResponse)
async def get_sync_logs(sync_type: str = None, limit: int = 50):
    from app.dependencies import sector_database
    
    try:
        df = sector_database.get_sync_logs(sync_type, limit)
        if df.empty:
            return SyncLogResponse(success=True, data=[])
        
        logs = df.to_dict('records')
        return SyncLogResponse(success=True, data=logs)
    
    except Exception as e:
        return SyncLogResponse(success=False, error=str(e))


@router.get("/daily", response_model=HotSectorsResponse)
async def get_sector_daily_data(sector_code: str, start_date: str = None, end_date: str = None):
    from app.dependencies import sector_database
    
    try:
        df = sector_database.get_sector_daily_data(sector_code, start_date, end_date)
        if df.empty:
            return HotSectorsResponse(success=True, data={'sector_code': sector_code, 'data': []})
        
        data = df.to_dict('records')
        return HotSectorsResponse(success=True, data={'sector_code': sector_code, 'data': data})
    
    except Exception as e:
        return HotSectorsResponse(success=False, error=str(e))


@router.get("/hot/history", response_model=HotSectorsResponse)
async def get_hot_sectors_history(start_date: str, end_date: str):
    from app.dependencies import sector_database
    
    try:
        df = sector_database.get_hot_sectors_history(start_date, end_date)
        if df.empty:
            return HotSectorsResponse(success=True, data={'hot_sectors': [], 'dates': []})
        
        hot_sectors = df.to_dict('records')
        dates = sorted(df['trade_date'].unique().tolist(), reverse=True)
        
        return HotSectorsResponse(success=True, data={'hot_sectors': hot_sectors, 'dates': dates})
    
    except Exception as e:
        return HotSectorsResponse(success=False, error=str(e))


@router.get("/stocks/{sector_code}", response_model=HotSectorsResponse)
async def get_stocks_by_sector(sector_code: str):
    from app.dependencies import sector_database
    
    try:
        stocks = sector_database.get_stocks_by_sector(sector_code)
        return HotSectorsResponse(success=True, data={'sector_code': sector_code, 'stocks': stocks})
    
    except Exception as e:
        return HotSectorsResponse(success=False, error=str(e))


@router.get("/stats", response_model=HotSectorsResponse)
async def get_database_stats():
    from app.dependencies import sector_database
    
    try:
        stats = sector_database.get_database_stats()
        return HotSectorsResponse(success=True, data=stats)
    
    except Exception as e:
        return HotSectorsResponse(success=False, error=str(e))


class SyncMembersRequest(BaseModel):
    effective_date: Optional[str] = None


class SyncMembersResponse(BaseModel):
    success: bool
    message: Optional[str] = None
    data: Optional[dict] = None
    error: Optional[str] = None


@router.post("/sync/members", response_model=SyncMembersResponse)
async def sync_all_sector_members(request: SyncMembersRequest):
    from app.dependencies import sector_syncer
    from datetime import datetime
    
    try:
        effective_date = request.effective_date or datetime.now().strftime('%Y%m%d')
        
        result = await sector_syncer.sync_all_members(effective_date)
        
        if result['success']:
            return SyncMembersResponse(
                success=True,
                message=f"成功同步{result['success_count']}/{result['total_sectors']}个板块的成分股",
                data=result
            )
        else:
            return SyncMembersResponse(
                success=False,
                message=f"同步完成，但有{result['fail_count']}个板块同步失败",
                data=result
            )
    
    except Exception as e:
        return SyncMembersResponse(success=False, error=str(e))
