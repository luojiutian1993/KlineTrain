from fastapi import APIRouter
from pydantic import BaseModel
from typing import List, Optional

router = APIRouter(prefix="/api/stocks", tags=["stocks"])


class MarketCapResponse(BaseModel):
    success: bool
    data: Optional[List[dict]] = None
    error: Optional[str] = None


class DailyResponse(BaseModel):
    success: bool
    data: Optional[List[dict]] = None
    error: Optional[str] = None


@router.get("/market_cap", response_model=MarketCapResponse)
async def get_market_cap(ts_codes: str, date: str):
    import sys
    sys.path.insert(0, '/Users/lin/dev/KlineTrain/backend')
    from main import tushare_client
    
    try:
        ts_code_list = ts_codes.split(',')
        df = tushare_client.get_daily_basic(date)
        
        if df.empty:
            return MarketCapResponse(success=True, data=[])
        
        result = []
        for _, row in df.iterrows():
            if row['ts_code'] in ts_code_list:
                result.append({
                    "ts_code": row['ts_code'],
                    "circ_mv": row['circ_mv'],
                })
        
        return MarketCapResponse(success=True, data=result)
    except Exception as e:
        return MarketCapResponse(success=False, error=str(e))


@router.get("/daily", response_model=DailyResponse)
async def get_daily_data(ts_codes: str, start_date: str, end_date: str):
    import sys
    sys.path.insert(0, '/Users/lin/dev/KlineTrain/backend')
    from main import tushare_client, cache_manager
    
    try:
        ts_code_list = ts_codes.split(',')
        
        cache_key = f"kline_{start_date}_{end_date}"
        df = cache_manager.get_kline(cache_key)
        if df is None:
            df = tushare_client.get_daily(ts_code_list, start_date, end_date)
            cache_manager.set_kline(cache_key, df)
        
        if df.empty:
            return DailyResponse(success=True, data=[])
        
        result = []
        for _, row in df.iterrows():
            result.append({
                "ts_code": row['ts_code'],
                "trade_date": row['trade_date'],
                "close": float(row['close']),
                "amount": float(row['amount']),
            })
        
        return DailyResponse(success=True, data=result)
    except Exception as e:
        return DailyResponse(success=False, error=str(e))
