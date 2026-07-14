from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import List, Optional

router = APIRouter(prefix="/api", tags=["trading_days"])


class TradingDaysResponse(BaseModel):
    success: bool
    data: Optional[List[str]] = None
    error: Optional[str] = None


@router.get("/trading_days", response_model=TradingDaysResponse)
async def get_trading_days(end_date: str, count: int = 66):
    import sys
    sys.path.insert(0, '/Users/lin/dev/KlineTrain/backend')
    from main import tushare_client
    
    try:
        trade_days = tushare_client.get_trade_days(end_date, count)
        return TradingDaysResponse(success=True, data=trade_days)
    except Exception as e:
        return TradingDaysResponse(success=False, error=str(e))
