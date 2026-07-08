import asyncio
import logging
from aiogram import Dispatcher
from utils import bot
from handlers import router
from database import init_db

async def main():
    logging.basicConfig(level=logging.INFO)
    
    # Initialize DB
    await init_db()
    
    dp = Dispatcher()
    dp.include_router(router)
    
    print("Starting SpyGram bot...")
    await dp.start_polling(bot)

if __name__ == "__main__":
    asyncio.run(main())
