from fastapi import APIRouter
from pydantic import BaseModel
from typing import List, Optional

router = APIRouter(prefix="/api", tags=["trading_days"])


class TradingDaysResponse(BaseModel):
    success: bool
    data: Optional[List[str]] = None
    error: Optional[str] = None


@router.get("/trading_days", response_model=TradingDaysResponse)
async def get_trading_days(end_date: str, count: int = 66):
    from app.dependencies import tushare_client
    
    try:
        trade_days = tushare_client.get_trade_days(end_date, count)
        return TradingDaysResponse(success=True, data=trade_days)
    except Exception as e:
        return TradingDaysResponse(success=False, error=str(e))
