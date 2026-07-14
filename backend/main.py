from fastapi import FastAPI
from dotenv import load_dotenv
import os

load_dotenv()

from app.api import trading_days, sectors, stocks, hot_sectors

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
    from app.dependencies import tushare_client
    token_valid = tushare_client.verify_token()
    return {"status": "healthy" if token_valid else "token_invalid", "token_valid": token_valid}


@app.get("/test_tushare")
async def test_tushare():
    from app.dependencies import tushare_client
    try:
        trade_days = tushare_client.get_trade_days('2026-07-12', count=5)
        industries = tushare_client.get_sw_industries('L3')
        
        return {
            "trade_days": trade_days,
            "industry_count": len(industries),
            "sample_industries": industries.head(5).to_dict('records') if not industries.empty else []
        }
    except Exception as e:
        return {"error": str(e)}
