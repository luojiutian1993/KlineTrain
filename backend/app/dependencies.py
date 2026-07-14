import os
from dotenv import load_dotenv
from tushare_client import TushareClient
from sector_calculator import SectorCalculator
from cache_manager import CacheManager

load_dotenv()

tushare_client = TushareClient()
sector_calculator = SectorCalculator()
cache_manager = CacheManager(ttl_hours=int(os.getenv('CACHE_TTL_HOURS', '24')))
