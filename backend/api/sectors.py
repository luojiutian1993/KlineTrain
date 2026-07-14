from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import List, Optional
import pandas as pd

router = APIRouter(prefix="/api/sectors", tags=["sectors"])


class SectorInfo(BaseModel):
    code: str
    name: str
    level: Optional[str] = None
    stock_count: Optional[int] = None


class SectorsResponse(BaseModel):
    success: bool
    data: Optional[List[SectorInfo]] = None
    error: Optional[str] = None


class MembersResponse(BaseModel):
    success: bool
    data: Optional[List[dict]] = None
    error: Optional[str] = None


@router.get("/industry", response_model=SectorsResponse)
async def get_industries(level: str = 'L3', date: Optional[str] = None):
    import sys
    sys.path.insert(0, '/Users/lin/dev/KlineTrain/backend')
    from main import tushare_client, cache_manager
    
    try:
        cache_key = f"industry_{level}"
        df = cache_manager.get_industries(cache_key)
        if df is None:
            df = tushare_client.get_sw_industries(level=level)
            cache_manager.set_industries(cache_key, df)
        
        if df.empty:
            return SectorsResponse(success=True, data=[])
        
        result = []
        for _, row in df.iterrows():
            result.append(SectorInfo(
                code=row.get('index_code', ''),
                name=row.get('industry_name', ''),
                level=row.get('level', level),
            ))
        
        return SectorsResponse(success=True, data=result)
    except Exception as e:
        return SectorsResponse(success=False, error=str(e))


@router.get("/concept", response_model=SectorsResponse)
async def get_concepts(date: Optional[str] = None):
    import sys
    sys.path.insert(0, '/Users/lin/dev/KlineTrain/backend')
    from main import tushare_client, cache_manager
    
    try:
        cache_key = "concepts"
        df = cache_manager.get_concepts(cache_key)
        if df is None:
            df = tushare_client.get_concept_list()
            cache_manager.set_concepts(cache_key, df)
        
        if df.empty:
            return SectorsResponse(success=True, data=[])
        
        result = []
        for _, row in df.iterrows():
            result.append(SectorInfo(
                code=row.get('id', ''),
                name=row.get('concept_name', ''),
            ))
        
        return SectorsResponse(success=True, data=result)
    except Exception as e:
        return SectorsResponse(success=False, error=str(e))


@router.get("/members", response_model=MembersResponse)
async def get_sector_members(sector_code: str, date: Optional[str] = None):
    import sys
    sys.path.insert(0, '/Users/lin/dev/KlineTrain/backend')
    from main import tushare_client, cache_manager
    
    try:
        cache_key = f"members_{sector_code}"
        df = cache_manager.get_members(cache_key)
        if df is None:
            df = tushare_client.get_index_member(sector_code, date)
            if df.empty:
                df = tushare_client.get_concept_detail(sector_code)
            cache_manager.set_members(cache_key, df)
        
        if df.empty:
            return MembersResponse(success=True, data=[])
        
        result = []
        for _, row in df.iterrows():
            result.append({
                "ts_code": row.get('con_code', ''),
                "name": row.get('name', ''),
                "list_date": row.get('list_date', ''),
            })
        
        return MembersResponse(success=True, data=result)
    except Exception as e:
        return MembersResponse(success=False, error=str(e))
