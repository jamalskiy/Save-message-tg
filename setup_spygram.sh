#!/bin/bash
echo 'Начинаем установку SpyGram...'
mkdir -p spygram_project/backend_bot
mkdir -p spygram_project/deploy_config
mkdir -p spygram_project/frontend/src/components
mkdir -p spygram_project/frontend/src/data
mkdir -p spygram_project/frontend/src/lib
cd spygram_project

echo 'Создаю deploy_config/docker-compose.yml...'
cat << 'EOF' > deploy_config/docker-compose.yml
version: '3.8'

services:
  bot:
    build: ./backend_bot
    restart: unless-stopped
    env_file:
      - .env
    depends_on:
      - db

  db:
    image: postgres:15-alpine
    restart: unless-stopped
    environment:
      POSTGRES_USER: ${POSTGRES_USER:-postgres}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:-password}
      POSTGRES_DB: ${POSTGRES_DB:-spygram}
    volumes:
      - postgres_data:/var/lib/postgresql/data

volumes:
  postgres_data:
EOF

echo 'Создаю deploy_config/nginx.conf...'
cat << 'EOF' > deploy_config/nginx.conf
server {
    listen 80;
    server_name nexsusapp.ru www.nexsusapp.ru;

    # Redirect HTTP to HTTPS
    location / {
        return 301 https://$host$request_uri;
    }
}

server {
    listen 443 ssl;
    server_name nexsusapp.ru www.nexsusapp.ru;

    # SSL Certificates (managed by Certbot)
    ssl_certificate /etc/letsencrypt/live/nexsusapp.ru/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/nexsusapp.ru/privkey.pem;
    include /etc/letsencrypt/options-ssl-nginx.conf;
    ssl_dhparam /etc/letsencrypt/ssl-dhparams.pem;

    # Serve the React Frontend (TWA)
    location / {
        root /var/www/nexsusapp.ru/html;
        index index.html index.htm;
        try_files $uri $uri/ /index.html;
    }

    # Proxy API requests to backend if needed (optional for future)
    # location /api/ {
    #     proxy_pass http://localhost:8000/;
    #     proxy_set_header Host $host;
    #     proxy_set_header X-Real-IP $remote_addr;
    # }
}
EOF

echo 'Создаю backend_bot/requirements.txt...'
cat << 'EOF' > backend_bot/requirements.txt
aiogram==3.4.1
SQLAlchemy==2.0.28
asyncpg==0.29.0
python-dotenv==1.0.1
EOF

echo 'Создаю backend_bot/Dockerfile...'
cat << 'EOF' > backend_bot/Dockerfile
FROM python:3.11-slim

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .

CMD ["python", "main.py"]
EOF

echo 'Создаю backend_bot/models.py...'
cat << 'EOF' > backend_bot/models.py
from sqlalchemy.orm import declarative_base, Mapped, mapped_column
from sqlalchemy import String, BigInteger, DateTime, UniqueConstraint

Base = declarative_base()

class BusinessConnectionModel(Base):
    __tablename__ = 'business_connections'
    
    connection_id: Mapped[str] = mapped_column(String, primary_key=True)
    owner_id: Mapped[int] = mapped_column(BigInteger, index=True)

class BusinessMessageModel(Base):
    __tablename__ = 'business_messages'
    
    # Using composite primary key mapped directly to the business logic
    connection_id: Mapped[str] = mapped_column(String, primary_key=True)
    chat_id: Mapped[int] = mapped_column(BigInteger, primary_key=True)
    message_id: Mapped[int] = mapped_column(BigInteger, primary_key=True)
    
    sender_id: Mapped[int] = mapped_column(BigInteger)
    text: Mapped[str] = mapped_column(String)
    sent_at: Mapped[DateTime] = mapped_column(DateTime(timezone=True))
EOF

echo 'Создаю backend_bot/handlers.py...'
cat << 'EOF' > backend_bot/handlers.py
from datetime import datetime, timezone
from aiogram import Router
from aiogram.types import BusinessConnection, Message, BusinessMessagesDeleted
from sqlalchemy import select, delete
from database import async_session
from models import BusinessConnectionModel, BusinessMessageModel
from utils import bot

router = Router()

# 1. Подключение бизнес-аккаунта
@router.business_connection()
async def handle_business_connection(connection: BusinessConnection):
    async with async_session() as session:
        if connection.is_enabled:
            new_conn = BusinessConnectionModel(
                connection_id=connection.id,
                owner_id=connection.user.id
            )
            session.add(new_conn)
            await session.merge(new_conn) # ON CONFLICT DO UPDATE essentially handled by merge if pk matches
            await session.commit()
            await bot.send_message(chat_id=connection.user.id, text="Бот подключён 👁️")
        else:
            result = await session.execute(
                select(BusinessConnectionModel.owner_id)
                .where(BusinessConnectionModel.connection_id == connection.id)
            )
            owner_id = result.scalar_one_or_none()
            
            await session.execute(
                delete(BusinessConnectionModel)
                .where(BusinessConnectionModel.connection_id == connection.id)
            )
            await session.commit()
            
            if owner_id:
                await bot.send_message(chat_id=owner_id, text="Бот отключён 😴")

# 2. Логирование сообщений
@router.business_message()
async def log_business_message(message: Message):
    async with async_session() as session:
        sender_title = message.from_user.full_name
        if message.from_user.username:
            sender_title += f" (@{message.from_user.username})"

        sent_at = message.date.replace(tzinfo=timezone.utc) if message.date else datetime.now(timezone.utc)
        
        # Upsert logic (SQLAlchemy ORM merge)
        msg_record = BusinessMessageModel(
            connection_id=message.business_connection_id,
            chat_id=message.chat.id,
            message_id=message.message_id,
            sender_id=message.from_user.id,
            text=f"[{sender_title}]: " + (message.text or "[Медиа/Не текст]"),
            sent_at=sent_at
        )
        await session.merge(msg_record)
        await session.commit()

# 3. Обработка удалений
@router.deleted_business_messages()
async def handle_deleted_business_messages(event: BusinessMessagesDeleted):
    async with async_session() as session:
        result = await session.execute(
            select(BusinessConnectionModel.owner_id)
            .where(BusinessConnectionModel.connection_id == event.business_connection_id)
        )
        owner_id = result.scalar_one_or_none()
        if not owner_id: 
            return
        
        deleted_at = datetime.now(timezone.utc)

        for msg_id in event.message_ids:
            msg_res = await session.execute(
                select(BusinessMessageModel)
                .where(
                    BusinessMessageModel.connection_id == event.business_connection_id,
                    BusinessMessageModel.chat_id == event.chat.id,
                    BusinessMessageModel.message_id == msg_id
                )
            )
            msg_data = msg_res.scalar_one_or_none()
            
            if msg_data and msg_data.sender_id != owner_id:
                saved_text = msg_data.text
                user_info = "[Неизвестный собеседник]"
                clean_text = saved_text
                
                if saved_text.startswith("[") and "]: " in saved_text:
                    user_info, clean_text = saved_text.split("]: ", 1)
                    user_info = user_info[1:]

                await bot.send_message(
                    chat_id=owner_id,
                    text=f"⚠️ <b>Сообщение удалено!</b>\n"
                         f"👤 <b>Кто:</b> {user_info}\n"
                         f"🕒 <b>Отправлено:</b> {msg_data.sent_at.strftime('%d.%m %H:%M:%S')}\n"
                         f"🗑 <b>Удалено:</b> {deleted_at.strftime('%d.%m %H:%M:%S')}\n\n"
                         f"<b>Текст:</b> {clean_text}",
                    parse_mode="HTML"
                )

# 4. Обработка редактирования
@router.edited_business_message()
async def handle_edited_business_message(message: Message):
    async with async_session() as session:
        result = await session.execute(
            select(BusinessConnectionModel.owner_id)
            .where(BusinessConnectionModel.connection_id == message.business_connection_id)
        )
        owner_id = result.scalar_one_or_none()
        if not owner_id: 
            return
        
        msg_res = await session.execute(
            select(BusinessMessageModel)
            .where(
                BusinessMessageModel.connection_id == message.business_connection_id,
                BusinessMessageModel.chat_id == message.chat.id,
                BusinessMessageModel.message_id == message.message_id
            )
        )
        old_msg = msg_res.scalar_one_or_none()
        
        if old_msg and old_msg.sender_id != owner_id:
            saved_text = old_msg.text
            clean_old_text = saved_text.split("]: ", 1)[1] if "]: " in saved_text else saved_text
            
            edit_at = datetime.fromtimestamp(message.edit_date, tz=timezone.utc) if message.edit_date else datetime.now(timezone.utc)
            
            await bot.send_message(
                chat_id=owner_id,
                text=f"✏️ <b>Сообщение отредактировано!</b>\n"
                     f"👤 <b>Кто:</b> {message.from_user.full_name}\n"
                     f"🕒 <b>Отправлено:</b> {old_msg.sent_at.strftime('%d.%m %H:%M:%S')}\n"
                     f"✍️ <b>Отредактировано:</b> {edit_at.strftime('%d.%m %H:%M:%S')}\n\n"
                     f"<b>Было:</b> {clean_old_text}\n"
                     f"<b>Стало:</b> {message.text}",
                parse_mode="HTML"
            )
        
        # Обновляем в БД
        if old_msg:
            old_msg.text = f"[{message.from_user.full_name}]: {message.text}"
            await session.commit()
EOF

echo 'Создаю backend_bot/database.py...'
cat << 'EOF' > backend_bot/database.py
import os
from sqlalchemy.ext.asyncio import create_async_engine, async_sessionmaker
from dotenv import load_dotenv

load_dotenv()

DATABASE_URL = os.getenv("DATABASE_URL", "postgresql+asyncpg://postgres:password@db:5432/spygram")

engine = create_async_engine(DATABASE_URL, echo=False)
async_session = async_sessionmaker(engine, expire_on_commit=False)

async def init_db():
    from models import Base
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
EOF

echo 'Создаю backend_bot/utils.py...'
cat << 'EOF' > backend_bot/utils.py
import os
from aiogram import Bot
from aiogram.client.default import DefaultBotProperties
from dotenv import load_dotenv

load_dotenv()

BOT_TOKEN = os.getenv("BOT_TOKEN")

bot = Bot(token=BOT_TOKEN, default=DefaultBotProperties(parse_mode='HTML'))
EOF

echo 'Создаю backend_bot/main.py...'
cat << 'EOF' > backend_bot/main.py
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
EOF

echo 'Создаю frontend/package.json...'
cat << 'EOF' > frontend/package.json
{
  "name": "react-example",
  "private": true,
  "version": "0.0.0",
  "type": "module",
  "scripts": {
    "dev": "vite --port=3000 --host=0.0.0.0",
    "build": "vite build",
    "preview": "vite preview",
    "clean": "rm -rf dist server.js",
    "lint": "tsc --noEmit"
  },
  "dependencies": {
    "@google/genai": "^2.4.0",
    "@tailwindcss/vite": "^4.1.14",
    "@vitejs/plugin-react": "^5.0.4",
    "clsx": "^2.1.1",
    "diff": "^9.0.0",
    "dotenv": "^17.2.3",
    "express": "^4.21.2",
    "lucide-react": "^0.546.0",
    "motion": "^12.23.24",
    "react": "^19.0.1",
    "react-dom": "^19.0.1",
    "tailwind-merge": "^3.6.0",
    "vite": "^6.2.3"
  },
  "devDependencies": {
    "@types/diff": "^7.0.2",
    "@types/express": "^4.17.21",
    "@types/node": "^22.14.0",
    "autoprefixer": "^10.4.21",
    "esbuild": "^0.25.0",
    "tailwindcss": "^4.1.14",
    "tsx": "^4.21.0",
    "typescript": "~5.8.2",
    "vite": "^6.2.3"
  }
}
EOF

echo 'Создаю frontend/tsconfig.json...'
cat << 'EOF' > frontend/tsconfig.json
{
  "compilerOptions": {
    "target": "ES2022",
    "experimentalDecorators": true,
    "useDefineForClassFields": false,
    "module": "ESNext",
    "lib": [
      "ES2022",
      "DOM",
      "DOM.Iterable"
    ],
    "skipLibCheck": true,
    "moduleResolution": "bundler",
    "isolatedModules": true,
    "moduleDetection": "force",
    "allowJs": true,
    "jsx": "react-jsx",
    "paths": {
      "@/*": [
        "./*"
      ]
    },
    "allowImportingTsExtensions": true,
    "noEmit": true
  }
}
EOF

echo 'Создаю frontend/vite.config.ts...'
cat << 'EOF' > frontend/vite.config.ts
import tailwindcss from '@tailwindcss/vite';
import react from '@vitejs/plugin-react';
import path from 'path';
import {defineConfig} from 'vite';

export default defineConfig(() => {
  return {
    plugins: [react(), tailwindcss()],
    resolve: {
      alias: {
        '@': path.resolve(__dirname, '.'),
      },
    },
    server: {
      // HMR is disabled in AI Studio via DISABLE_HMR env var.
      // Do not modifyâfile watching is disabled to prevent flickering during agent edits.
      hmr: process.env.DISABLE_HMR !== 'true',
      // Disable file watching when DISABLE_HMR is true to save CPU during agent edits.
      watch: process.env.DISABLE_HMR === 'true' ? null : {},
    },
  };
});
EOF

echo 'Создаю frontend/index.html...'
cat << 'EOF' > frontend/index.html
<!doctype html>
<html lang="en">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
    <title>SpyGram</title>
    <script src="https://telegram.org/js/telegram-web-app.js"></script>
  </head>
  <body>
    <div id="root"></div>
    <script type="module" src="/src/main.tsx"></script>
  </body>
</html>
EOF

echo 'Создаю frontend/src/App.tsx...'
cat << 'EOF' > frontend/src/App.tsx
import { useState, useEffect } from 'react';
import { Activity, MessageSquare, Settings } from 'lucide-react';
import { FeedTab } from './components/FeedTab';
import { ChatsTab } from './components/ChatsTab';
import { SettingsTab } from './components/SettingsTab';
import { cn } from './lib/utils';

type Tab = 'feed' | 'chats' | 'settings';

export default function App() {
  const [activeTab, setActiveTab] = useState<Tab>('feed');

  useEffect(() => {
    const tg = (window as any).Telegram?.WebApp;
    if (tg) {
      tg.ready();
      tg.expand();
      tg.setHeaderColor('bg_color');
    }
  }, []);

  return (
    <div className="min-h-[100dvh] pb-[80px] bg-white relative max-w-md mx-auto shadow-2xl border-x border-gray-100">
      
      <main>
        {activeTab === 'feed' && <FeedTab />}
        {activeTab === 'chats' && <ChatsTab />}
        {activeTab === 'settings' && <SettingsTab />}
      </main>

      <nav className="fixed bottom-0 left-1/2 -translate-x-1/2 w-full max-w-md bg-white/90 backdrop-blur-md border-t border-gray-200 pb-safe pt-2 px-6 flex justify-between items-center z-40 h-[80px] shadow-[0_-4px_20px_rgba(0,0,0,0.04)]">
        <NavItem 
          icon={<Activity className="w-6 h-6" />} 
          label="Лента" 
          isActive={activeTab === 'feed'} 
          onClick={() => setActiveTab('feed')} 
        />
        <NavItem 
          icon={<MessageSquare className="w-6 h-6" />} 
          label="Чаты" 
          isActive={activeTab === 'chats'} 
          onClick={() => setActiveTab('chats')} 
        />
        <NavItem 
          icon={<Settings className="w-6 h-6" />} 
          label="Настройки" 
          isActive={activeTab === 'settings'} 
          onClick={() => setActiveTab('settings')} 
        />
      </nav>
      
    </div>
  );
}

function NavItem({ icon, label, isActive, onClick }: { icon: React.ReactNode, label: string, isActive: boolean, onClick: () => void }) {
  return (
    <button 
      onClick={onClick}
      className={cn(
        "flex flex-col items-center gap-1 min-w-[64px] transition-all duration-200 active:scale-95",
        isActive ? "text-blue-600" : "text-gray-400 hover:text-gray-600"
      )}
    >
      <div className={cn("p-1 rounded-full transition-colors", isActive && "bg-blue-50")}>
        {icon}
      </div>
      <span className="text-[11px] font-medium tracking-wide">{label}</span>
    </button>
  );
}
EOF

echo 'Создаю frontend/src/main.tsx...'
cat << 'EOF' > frontend/src/main.tsx
import {StrictMode} from 'react';
import {createRoot} from 'react-dom/client';
import App from './App.tsx';
import './index.css';

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <App />
  </StrictMode>,
);
EOF

echo 'Создаю frontend/src/index.css...'
cat << 'EOF' > frontend/src/index.css
@import "tailwindcss";

@theme {
  --spacing-safe: env(safe-area-inset-bottom);
}

@layer utilities {
  .pb-safe {
    padding-bottom: max(env(safe-area-inset-bottom, 20px), 20px);
  }
}
EOF

echo 'Создаю frontend/src/types.ts...'
cat << 'EOF' > frontend/src/types.ts
export type User = {
  id: string;
  name: string;
  avatarUrl: string;
};

export type Revision = {
  id: string;
  text: string;
  timestamp: number;
};

export type Message = {
  id: string;
  chatId: string;
  senderId: string;
  text: string;
  status: 'active' | 'deleted';
  timestamp: number;
  revisions: Revision[];
};

export type Chat = {
  id: string;
  name: string;
  avatarUrl: string;
  participants: User[];
  messages: Message[];
};

export type FeedEvent = {
  id: string;
  type: 'edited' | 'deleted';
  messageId: string;
  chatId: string;
  chatName: string;
  sender: User;
  oldText: string;
  newText?: string;
  timestamp: number;
};
EOF

echo 'Создаю frontend/src/lib/utils.ts...'
cat << 'EOF' > frontend/src/lib/utils.ts
import { clsx, type ClassValue } from "clsx";
import { twMerge } from "tailwind-merge";

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs));
}

export function formatTime(timestamp: number): string {
  const date = new Date(timestamp);
  return date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
}
EOF

echo 'Создаю frontend/src/data/mock.ts...'
cat << 'EOF' > frontend/src/data/mock.ts
import { Chat, FeedEvent, User } from '../types';

const users: Record<string, User> = {
  u1: { id: 'u1', name: 'Алексей', avatarUrl: 'https://i.pravatar.cc/150?u=u1' },
  u2: { id: 'u2', name: 'Мария', avatarUrl: 'https://i.pravatar.cc/150?u=u2' },
  u3: { id: 'u3', name: 'Иван', avatarUrl: 'https://i.pravatar.cc/150?u=u3' },
  u4: { id: 'u4', name: 'Анна', avatarUrl: 'https://i.pravatar.cc/150?u=u4' },
  u5: { id: 'u5', name: 'Сергей (Разработчик)', avatarUrl: 'https://i.pravatar.cc/150?u=u5' },
  u6: { id: 'u6', name: 'Елена', avatarUrl: 'https://i.pravatar.cc/150?u=u6' },
  u7: { id: 'u7', name: 'Дмитрий (Заказчик)', avatarUrl: 'https://i.pravatar.cc/150?u=u7' },
  me: { id: 'me', name: 'Я', avatarUrl: 'https://i.pravatar.cc/150?u=me' },
};

const now = Date.now();

export const mockChats: Chat[] = [
  {
    id: 'c1',
    name: 'Алексей',
    avatarUrl: users.u1.avatarUrl,
    participants: [users.u1, users.me],
    messages: [
      {
        id: 'm1',
        chatId: 'c1',
        senderId: 'u1',
        text: 'Привет, как дела? Я сегодня немного задержусь, буду примерно в 19:30.',
        status: 'active',
        timestamp: now - 3600000,
        revisions: [
          { id: 'r1', text: 'Привет, как дела? Я буду вовремя.', timestamp: now - 3700000 }
        ]
      },
      {
        id: 'm2',
        chatId: 'c1',
        senderId: 'me',
        text: 'Окей, без проблем!',
        status: 'active',
        timestamp: now - 3500000,
        revisions: []
      },
      {
        id: 'm3',
        chatId: 'c1',
        senderId: 'u1',
        text: 'Это сообщение было удалено',
        status: 'deleted',
        timestamp: now - 3000000,
        revisions: [
          { id: 'r2', text: 'Слушай, а ты купил билеты?', timestamp: now - 3000000 }
        ]
      }
    ]
  },
  {
    id: 'c2',
    name: 'Мария',
    avatarUrl: users.u2.avatarUrl,
    participants: [users.u2, users.me],
    messages: [
      {
        id: 'm4',
        chatId: 'c2',
        senderId: 'u2',
        text: 'Пойдем завтра в кино на вечерний сеанс.',
        status: 'active',
        timestamp: now - 86400000,
        revisions: [
          { id: 'r3', text: 'Пойдем сегодня в кино на вечерний сеанс.', timestamp: now - 87000000 }
        ]
      }
    ]
  },
  {
    id: 'c3',
    name: 'Иван',
    avatarUrl: users.u3.avatarUrl,
    participants: [users.u3, users.me],
    messages: [
      {
        id: 'm5',
        chatId: 'c3',
        senderId: 'u3',
        text: 'Я скинул тебе деньги на карту за вчерашний ужин.',
        status: 'active',
        timestamp: now - 1200000,
        revisions: [
          { id: 'r4', text: 'Я скину тебе деньги на карту за вчерашний ужин вечером.', timestamp: now - 1500000 }
        ]
      }
    ]
  },
  {
    id: 'c4',
    name: 'Анна',
    avatarUrl: users.u4.avatarUrl,
    participants: [users.u4, users.me],
    messages: [
      {
        id: 'm6',
        chatId: 'c4',
        senderId: 'u4',
        text: 'Это сообщение было удалено',
        status: 'deleted',
        timestamp: now - 500000,
        revisions: [
          { id: 'r5', text: 'Ты не забыл про наш договор?', timestamp: now - 500000 }
        ]
      }
    ]
  },
  {
    id: 'c5',
    name: 'Дмитрий (Заказчик)',
    avatarUrl: users.u7.avatarUrl,
    participants: [users.u7, users.me],
    messages: [
      {
        id: 'm10',
        chatId: 'c5',
        senderId: 'u7',
        text: 'Коллеги, давайте финально: завтра в 14:00 созвон в зуме. Подготовьте, пожалуйста, смету по всем этапам и макеты главной страницы. Очень жду!',
        status: 'active',
        timestamp: now - 1000000,
        revisions: [
          { id: 'r10_0', text: 'Давайте созвонимся.', timestamp: now - 3000000 },
          { id: 'r10_1', text: 'Созвон сегодня вечером, обсудим смету.', timestamp: now - 2500000 },
          { id: 'r10_2', text: 'Завтра в 12:00 созвон. Подготовьте смету.', timestamp: now - 2000000 },
          { id: 'r10_3', text: 'Завтра в 14:00 созвон в зуме. Подготовьте смету и макеты главной страницы.', timestamp: now - 1500000 }
        ]
      }
    ]
  },
  {
    id: 'c6',
    name: 'Елена',
    avatarUrl: users.u6.avatarUrl,
    participants: [users.u6, users.me],
    messages: [
      {
        id: 'm11',
        chatId: 'c6',
        senderId: 'u6',
        text: 'Всем привет! Напоминаю, что в это воскресенье мы идем в театр. Постарайтесь не опаздывать, билеты у меня, встретимся у входа за 20 минут до начала спектакля.',
        status: 'active',
        timestamp: now - 5000000,
        revisions: [
          { id: 'r11_1', text: 'Всем привет! Напоминаю, что в это воскресенье мы идем в театр. Встретимся там.', timestamp: now - 5500000 }
        ]
      }
    ]
  }
];

export const mockFeedEvents: FeedEvent[] = [
  {
    id: 'f10',
    type: 'edited',
    messageId: 'm10',
    chatId: 'c5',
    chatName: 'Дмитрий (Заказчик)',
    sender: users.u7,
    oldText: 'Завтра в 14:00 созвон в зуме. Подготовьте смету и макеты главной страницы.',
    newText: 'Коллеги, давайте финально: завтра в 14:00 созвон в зуме. Подготовьте, пожалуйста, смету по всем этапам и макеты главной страницы. Очень жду!',
    timestamp: now - 1000000,
  },
  {
    id: 'f11',
    type: 'edited',
    messageId: 'm11',
    chatId: 'c6',
    chatName: 'Елена',
    sender: users.u6,
    oldText: 'Всем привет! Напоминаю, что в это воскресенье мы идем в театр. Встретимся там.',
    newText: 'Всем привет! Напоминаю, что в это воскресенье мы идем в театр. Постарайтесь не опаздывать, билеты у меня, встретимся у входа за 20 минут до начала спектакля.',
    timestamp: now - 5000000,
  },
  {
    id: 'f4',
    type: 'deleted',
    messageId: 'm6',
    chatId: 'c4',
    chatName: 'Анна',
    sender: users.u4,
    oldText: 'Ты не забыл про наш договор?',
    timestamp: now - 500000,
  },
  {
    id: 'f5',
    type: 'edited',
    messageId: 'm5',
    chatId: 'c3',
    chatName: 'Иван',
    sender: users.u3,
    oldText: 'Я скину тебе деньги на карту за вчерашний ужин вечером.',
    newText: 'Я скинул тебе деньги на карту за вчерашний ужин.',
    timestamp: now - 1200000,
  },
  {
    id: 'f2',
    type: 'deleted',
    messageId: 'm3',
    chatId: 'c1',
    chatName: 'Алексей',
    sender: users.u1,
    oldText: 'Слушай, а ты купил билеты?',
    timestamp: now - 2900000,
  },
  {
    id: 'f3',
    type: 'edited',
    messageId: 'm1',
    chatId: 'c1',
    chatName: 'Алексей',
    sender: users.u1,
    oldText: 'Привет, как дела? Я буду вовремя.',
    newText: 'Привет, как дела? Я сегодня немного задержусь, буду примерно в 19:30.',
    timestamp: now - 3600000,
  },
  {
    id: 'f1',
    type: 'edited',
    messageId: 'm4',
    chatId: 'c2',
    chatName: 'Мария',
    sender: users.u2,
    oldText: 'Пойдем сегодня в кино на вечерний сеанс.',
    newText: 'Пойдем завтра в кино на вечерний сеанс.',
    timestamp: now - 86400000,
  }
];
EOF

echo 'Создаю frontend/src/components/FeedTab.tsx...'
cat << 'EOF' > frontend/src/components/FeedTab.tsx
import React, { useState } from 'react';
import { mockFeedEvents } from '../data/mock';
import { FeedEvent } from '../types';
import { DiffViewer } from './DiffViewer';
import { formatTime } from '../lib/utils';
import { Modal } from './Modal';
import { Trash2, Edit2, Clock } from 'lucide-react';

export function FeedTab() {
  const [selectedEvent, setSelectedEvent] = useState<FeedEvent | null>(null);

  return (
    <div className="pb-24">
      <header className="sticky top-0 z-30 bg-white/80 backdrop-blur-md border-b border-gray-100 px-4 py-4">
        <h1 className="text-2xl font-bold text-gray-900 tracking-tight">Лента изменений</h1>
      </header>

      <div className="p-4 space-y-4">
        {mockFeedEvents.map((event) => (
          <div 
            key={event.id}
            onClick={() => setSelectedEvent(event)}
            className="bg-white rounded-2xl p-4 shadow-sm border border-gray-100 cursor-pointer active:scale-[0.98] transition-transform"
          >
            <div className="flex items-center justify-between mb-3">
              <div className="flex items-center gap-3">
                <img 
                  src={event.sender.avatarUrl} 
                  alt={event.sender.name} 
                  className="w-10 h-10 rounded-full border border-gray-100 object-cover"
                />
                <div>
                  <p className="font-medium text-gray-900 text-sm">{event.sender.name}</p>
                  <p className="text-xs text-gray-500">{event.chatName}</p>
                </div>
              </div>
              
              <div className="flex flex-col items-end gap-1">
                <span className="text-xs text-gray-400 flex items-center gap-1">
                  <Clock className="w-3 h-3" />
                  {formatTime(event.timestamp)}
                </span>
                <span className={`text-[10px] px-2 py-0.5 rounded-full font-medium flex items-center gap-1 ${
                  event.type === 'edited' 
                    ? 'bg-blue-50 text-blue-600' 
                    : 'bg-red-50 text-red-600'
                }`}>
                  {event.type === 'edited' ? <Edit2 className="w-3 h-3" /> : <Trash2 className="w-3 h-3" />}
                  {event.type === 'edited' ? 'Изменено' : 'Удалено'}
                </span>
              </div>
            </div>

            {/* line-clamp-3 ensures it stays visually compact in the feed */}
            <div className="line-clamp-3 text-sm">
              <DiffViewer 
                oldText={event.oldText} 
                newText={event.newText} 
              />
            </div>
          </div>
        ))}
      </div>

      <Modal 
        isOpen={!!selectedEvent} 
        onClose={() => setSelectedEvent(null)}
        title={selectedEvent?.type === 'edited' ? "История редактирования" : "Удаленное сообщение"}
      >
        {selectedEvent && (
          <div className="space-y-6">
            <div className="flex items-center gap-3 pb-4 border-b border-gray-100">
               <img 
                  src={selectedEvent.sender.avatarUrl} 
                  alt={selectedEvent.sender.name} 
                  className="w-12 h-12 rounded-full border border-gray-100 object-cover"
                />
                <div>
                  <p className="font-medium text-gray-900">{selectedEvent.sender.name}</p>
                  <p className="text-sm text-gray-500">Чат: {selectedEvent.chatName}</p>
                </div>
            </div>
            
            <div className="space-y-2">
              <h3 className="text-sm font-semibold text-gray-900 flex items-center gap-2">
                Сравнение текста
              </h3>
              <div className="bg-gray-50 rounded-xl p-4 text-sm border border-gray-100">
                <DiffViewer 
                  oldText={selectedEvent.oldText} 
                  newText={selectedEvent.newText} 
                />
              </div>
            </div>

            {selectedEvent.type === 'edited' && (
              <div className="space-y-3 pt-2">
                <div className="bg-red-50/50 rounded-xl p-4 border border-red-100">
                  <p className="text-xs font-semibold text-red-600 mb-1 uppercase tracking-wider">Было</p>
                  <p className="text-sm text-gray-700 whitespace-pre-wrap">{selectedEvent.oldText}</p>
                </div>
                <div className="bg-green-50/50 rounded-xl p-4 border border-green-100">
                  <p className="text-xs font-semibold text-green-600 mb-1 uppercase tracking-wider">Стало</p>
                  <p className="text-sm text-gray-700 whitespace-pre-wrap">{selectedEvent.newText}</p>
                </div>
              </div>
            )}
          </div>
        )}
      </Modal>
    </div>
  );
}
EOF

echo 'Создаю frontend/src/components/ChatsTab.tsx...'
cat << 'EOF' > frontend/src/components/ChatsTab.tsx
import React, { useState } from 'react';
import { mockChats } from '../data/mock';
import { Chat, Message } from '../types';
import { formatTime, cn } from '../lib/utils';
import { ArrowLeft, MoreHorizontal, History, Info } from 'lucide-react';
import { Modal } from './Modal';
import { DiffViewer } from './DiffViewer';

export function ChatsTab() {
  const [activeChat, setActiveChat] = useState<Chat | null>(null);

  if (activeChat) {
    return <ChatDetailView chat={activeChat} onBack={() => setActiveChat(null)} />;
  }

  return (
    <div className="pb-24">
      <header className="sticky top-0 z-30 bg-white/80 backdrop-blur-md border-b border-gray-100 px-4 py-4">
        <h1 className="text-2xl font-bold text-gray-900 tracking-tight">Чаты</h1>
      </header>

      <div className="divide-y divide-gray-100">
        {mockChats.map((chat) => {
          const lastMessage = chat.messages[chat.messages.length - 1];
          return (
            <div 
              key={chat.id}
              onClick={() => setActiveChat(chat)}
              className="flex items-center gap-4 p-4 hover:bg-gray-50 cursor-pointer transition-colors active:bg-gray-100"
            >
              <img 
                src={chat.avatarUrl} 
                alt={chat.name} 
                className="w-14 h-14 rounded-full object-cover border border-gray-100 shrink-0"
              />
              <div className="flex-1 min-w-0">
                <div className="flex justify-between items-baseline mb-1">
                  <h2 className="font-semibold text-gray-900 truncate">{chat.name}</h2>
                  {lastMessage && (
                    <span className="text-xs text-gray-400 shrink-0 ml-2">
                      {formatTime(lastMessage.timestamp)}
                    </span>
                  )}
                </div>
                {lastMessage && (
                  <p className="text-sm text-gray-500 truncate">
                    {lastMessage.senderId === 'me' ? 'Вы: ' : ''}
                    {lastMessage.status === 'deleted' ? 'Сообщение удалено' : lastMessage.text}
                  </p>
                )}
              </div>
            </div>
          );
        })}
      </div>
    </div>
  );
}

function ChatDetailView({ chat, onBack }: { chat: Chat; onBack: () => void }) {
  const [historyModalMessage, setHistoryModalMessage] = useState<Message | null>(null);

  return (
    <div className="flex flex-col min-h-[100dvh] bg-gray-50">
      <header className="sticky top-0 z-30 bg-white/90 backdrop-blur-md border-b border-gray-200 px-2 py-3 flex items-center gap-3 shadow-sm">
        <button 
          onClick={onBack}
          className="p-2 hover:bg-gray-100 rounded-full transition-colors active:scale-95"
        >
          <ArrowLeft className="w-6 h-6 text-gray-700" />
        </button>
        <img 
          src={chat.avatarUrl} 
          alt={chat.name} 
          className="w-10 h-10 rounded-full object-cover border border-gray-100"
        />
        <div>
          <h2 className="font-semibold text-gray-900 leading-tight">{chat.name}</h2>
          <p className="text-xs text-gray-500">Только чтение</p>
        </div>
      </header>

      <div className="p-4 space-y-4 pb-24">
        <div className="bg-blue-50 text-blue-800 p-3 rounded-xl text-sm flex items-start gap-3 mb-6">
          <Info className="w-5 h-5 shrink-0 mt-0.5" />
          <p>Этот чат находится в режиме наблюдения. Поле ввода отключено. Вы можете просматривать историю изменений чужих сообщений.</p>
        </div>

        {chat.messages.map((message) => {
          const isMe = message.senderId === 'me';
          const isEdited = message.revisions.length > 0;
          const sender = chat.participants.find(p => p.id === message.senderId);

          return (
            <div key={message.id} className={cn("flex flex-col max-w-[85%]", isMe ? "ml-auto items-end" : "mr-auto items-start")}>
              {!isMe && sender && (
                <span className="text-xs text-gray-500 ml-1 mb-1">{sender.name}</span>
              )}
              
              <div className={cn("flex items-end gap-2 group", isMe && "flex-row-reverse")}>
                <div className={cn(
                  "px-4 py-2 rounded-2xl text-sm",
                  isMe 
                    ? "bg-blue-600 text-white rounded-br-sm" 
                    : "bg-white text-gray-900 border border-gray-100 shadow-sm rounded-bl-sm",
                  message.status === 'deleted' && "opacity-50 italic"
                )}>
                  {message.status === 'deleted' ? 'Это сообщение было удалено.' : message.text}
                  <div className={cn(
                    "text-[10px] text-right mt-1 opacity-70",
                    isMe ? "text-blue-100" : "text-gray-400"
                  )}>
                    {formatTime(message.timestamp)}
                    {isEdited && !isMe && " (изменено)"}
                  </div>
                </div>

                {!isMe && isEdited && (
                  <MessageMenu onShowHistory={() => setHistoryModalMessage(message)} />
                )}
              </div>
            </div>
          );
        })}
      </div>

      <Modal
        isOpen={!!historyModalMessage}
        onClose={() => setHistoryModalMessage(null)}
        title="История сообщения"
      >
        {historyModalMessage && (
          <div className="space-y-6">
             <div className="space-y-4">
              {(() => {
                const allVersions = [...historyModalMessage.revisions].sort((a, b) => a.timestamp - b.timestamp);
                const isDeleted = historyModalMessage.status === 'deleted';
                
                const steps = [...allVersions];
                if (!isDeleted) {
                  steps.push({ id: 'current', text: historyModalMessage.text, timestamp: historyModalMessage.timestamp });
                }

                return (
                  <>
                    {steps.map((step, index) => {
                      const isFirst = index === 0;
                      const isLast = !isDeleted && index === steps.length - 1;
                      const prevText = isFirst ? null : steps[index - 1].text;
                      
                      return (
                        <div key={step.id} className={cn("relative pl-4", index === steps.length - 1 && !isDeleted ? "border-l-2 border-transparent" : "border-l-2 border-blue-200")}>
                          <div className={cn("absolute -left-[5px] top-1.5 w-2 h-2 rounded-full", isLast ? "bg-green-500" : (isFirst ? "bg-gray-400" : "bg-blue-500"))} />
                          <span className={cn("text-xs font-medium", isLast ? "text-green-600" : (isFirst ? "text-gray-500" : "text-blue-500"))}>
                            {isFirst ? "Исходное сообщение" : isLast ? "Текущая версия" : `Изменение ${index}`} ({formatTime(step.timestamp)})
                          </span>
                          <div className={cn("mt-1 rounded-lg p-3 text-sm border shadow-sm", isLast ? "bg-white border-green-100" : "bg-gray-50 border-gray-100")}>
                            {isFirst ? (
                              <div className="whitespace-pre-wrap text-gray-800">{step.text}</div>
                            ) : (
                              <DiffViewer oldText={prevText!} newText={step.text} />
                            )}
                          </div>
                        </div>
                      );
                    })}
                    {isDeleted && (
                      <div className="relative pl-4 border-l-2 border-transparent pt-2">
                        <div className="absolute -left-[5px] top-3.5 w-2 h-2 rounded-full bg-red-500" />
                        <span className="text-xs font-medium text-red-600">Сообщение удалено ({formatTime(historyModalMessage.timestamp)})</span>
                      </div>
                    )}
                  </>
                );
              })()}
             </div>
          </div>
        )}
      </Modal>
    </div>
  );
}

function MessageMenu({ onShowHistory }: { onShowHistory: () => void }) {
  const [isOpen, setIsOpen] = useState(false);

  return (
    <div className="relative">
      <button 
        onClick={() => setIsOpen(!isOpen)}
        onBlur={() => setTimeout(() => setIsOpen(false), 150)}
        className="p-1.5 text-gray-400 hover:text-gray-600 hover:bg-gray-100 rounded-full transition-colors focus:opacity-100"
      >
        <MoreHorizontal className="w-5 h-5" />
      </button>

      {isOpen && (
        <div className="absolute bottom-full left-1/2 -translate-x-1/2 mb-2 w-40 bg-white rounded-xl shadow-lg border border-gray-100 py-1 z-10 animate-in fade-in zoom-in-95 duration-100">
          <button 
            onClick={() => {
              setIsOpen(false);
              onShowHistory();
            }}
            className="w-full text-left px-4 py-2 text-sm text-gray-700 hover:bg-gray-50 flex items-center gap-2"
          >
            <History className="w-4 h-4 text-gray-400" />
            История
          </button>
        </div>
      )}
    </div>
  );
}
EOF

echo 'Создаю frontend/src/components/SettingsTab.tsx...'
cat << 'EOF' > frontend/src/components/SettingsTab.tsx
import React, { useState } from 'react';
import { HelpCircle, Trash2, Info } from 'lucide-react';
import { Modal } from './Modal';

export function SettingsTab() {
  const [isHelpOpen, setIsHelpOpen] = useState(false);
  const [isDataOpen, setIsDataOpen] = useState(false);
  const [isFaqOpen, setIsFaqOpen] = useState(false);

  return (
    <div className="pb-24 min-h-[100dvh] bg-gray-50">
      <header className="sticky top-0 z-30 bg-white/80 backdrop-blur-md border-b border-gray-100 px-4 py-4">
        <h1 className="text-2xl font-bold text-gray-900 tracking-tight">Настройки</h1>
      </header>

      <div className="p-4 space-y-6">
        <div className="bg-white rounded-2xl p-4 shadow-sm border border-gray-100 flex items-center gap-4">
          <img 
            src="https://i.pravatar.cc/150?u=me" 
            alt="My Profile" 
            className="w-16 h-16 rounded-full object-cover border-2 border-gray-50"
          />
          <div>
            <h2 className="text-lg font-bold text-gray-900">Мой Профиль</h2>
            <p className="text-sm text-gray-500">+7 (999) 123-45-67</p>
          </div>
        </div>

        <div className="bg-white rounded-2xl shadow-sm border border-gray-100 overflow-hidden">
          <SettingRow 
            icon={<HelpCircle className="w-5 h-5 text-orange-500" />} 
            label="Помощь" 
            hasBorder={false} 
            onClick={() => setIsHelpOpen(true)}
          />
        </div>

        <div className="text-center text-xs text-gray-400 pt-4">
          SpyGram v1.0.0
        </div>
      </div>

      <Modal isOpen={isHelpOpen} onClose={() => setIsHelpOpen(false)} title="Помощь">
        <div className="space-y-2 p-2">
           <div 
             onClick={() => {
               setIsHelpOpen(false);
               setIsDataOpen(true);
             }}
             className="bg-white p-4 rounded-xl border border-gray-100 shadow-sm flex items-center gap-3 cursor-pointer hover:bg-gray-50 active:bg-gray-100 transition-colors"
           >
              <div className="p-2 bg-red-50 rounded-lg">
                <Trash2 className="w-5 h-5 text-red-500" />
              </div>
              <span className="font-medium text-gray-900 flex-1">Мои данные</span>
              <div className="w-2 h-2 border-t-2 border-r-2 border-gray-300 rotate-45" />
           </div>

           <div 
             onClick={() => {
               setIsHelpOpen(false);
               setIsFaqOpen(true);
             }}
             className="bg-white p-4 rounded-xl border border-gray-100 shadow-sm flex items-center gap-3 cursor-pointer hover:bg-gray-50 active:bg-gray-100 transition-colors"
           >
              <div className="p-2 bg-blue-50 rounded-lg">
                <Info className="w-5 h-5 text-blue-500" />
              </div>
              <span className="font-medium text-gray-900 flex-1">FAQ</span>
              <div className="w-2 h-2 border-t-2 border-r-2 border-gray-300 rotate-45" />
           </div>
        </div>
      </Modal>

      <Modal isOpen={isDataOpen} onClose={() => setIsDataOpen(false)} title="Мои данные">
        <div className="space-y-4 p-2 text-sm text-gray-700">
           <p>Здесь вы можете управлять своими данными, собранными приложением SpyGram.</p>
           <button 
             onClick={() => {
                alert('Запрос на удаление данных отправлен.');
                setIsDataOpen(false);
             }}
             className="w-full bg-red-50 text-red-600 font-semibold py-3 px-4 rounded-xl border border-red-100 hover:bg-red-100 active:scale-95 transition-all"
           >
             Запросить удаление всех данных
           </button>
        </div>
      </Modal>

      <Modal isOpen={isFaqOpen} onClose={() => setIsFaqOpen(false)} title="FAQ">
        <div className="space-y-4 p-2">
           <div className="bg-gray-50 p-4 rounded-xl border border-gray-100">
             <h3 className="font-semibold text-gray-900 mb-2">Какие чаты может просматривать бот?</h3>
             <p className="text-sm text-gray-700">Бизнес бот не может смотреть ничего кроме личных чатов, которые именно разрешили вы.</p>
           </div>
        </div>
      </Modal>
    </div>
  );
}

function SettingRow({ icon, label, hasBorder = true, onClick }: { icon: React.ReactNode, label: string, hasBorder?: boolean, onClick?: () => void }) {
  return (
    <div 
      onClick={onClick}
      className={`flex items-center gap-3 p-4 active:bg-gray-50 transition-colors cursor-pointer ${hasBorder ? 'border-b border-gray-100' : ''}`}
    >
      <div className="p-2 bg-gray-50 rounded-xl">
        {icon}
      </div>
      <span className="font-medium text-gray-700 flex-1">{label}</span>
      <div className="w-2 h-2 border-t-2 border-r-2 border-gray-300 rotate-45" />
    </div>
  );
}
EOF

echo 'Создаю frontend/src/components/DiffViewer.tsx...'
cat << 'EOF' > frontend/src/components/DiffViewer.tsx
import React from 'react';
import { diffWords } from 'diff';
import { cn } from '../lib/utils';

interface DiffViewerProps {
  oldText: string;
  newText?: string;
  className?: string;
}

export function DiffViewer({ oldText, newText, className }: DiffViewerProps) {
  if (!newText) {
    // Handling deleted message
    return (
      <div className={cn("text-red-500 bg-red-50/50 p-2 rounded-md line-through", className)}>
        {oldText}
      </div>
    );
  }

  const differences = diffWords(oldText, newText);

  return (
    <div className={cn("text-gray-800 leading-relaxed whitespace-pre-wrap", className)}>
      {differences.map((part, index) => {
        if (part.added) {
          return (
            <span key={index} className="bg-green-200 text-green-900 rounded-sm px-0.5">
              {part.value}
            </span>
          );
        }
        if (part.removed) {
          return (
            <span key={index} className="bg-red-200 text-red-900 line-through rounded-sm px-0.5">
              {part.value}
            </span>
          );
        }
        return <span key={index}>{part.value}</span>;
      })}
    </div>
  );
}
EOF

echo 'Создаю frontend/src/components/Modal.tsx...'
cat << 'EOF' > frontend/src/components/Modal.tsx
import React, { useEffect } from 'react';
import { X } from 'lucide-react';
import { cn } from '../lib/utils';

interface ModalProps {
  isOpen: boolean;
  onClose: () => void;
  title: string;
  children: React.ReactNode;
}

export function Modal({ isOpen, onClose, title, children }: ModalProps) {
  useEffect(() => {
    if (isOpen) {
      document.body.style.overflow = 'hidden';
    } else {
      document.body.style.overflow = 'unset';
    }
    return () => {
      document.body.style.overflow = 'unset';
    };
  }, [isOpen]);

  if (!isOpen) return null;

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/50 backdrop-blur-sm animate-in fade-in duration-200">
      <div 
        className="fixed inset-0" 
        onClick={onClose}
      />
      <div className="relative w-full max-w-lg bg-white rounded-2xl shadow-xl overflow-hidden flex flex-col max-h-[90vh] animate-in zoom-in-95 duration-200">
        <div className="flex items-center justify-between p-4 border-b border-gray-100 shrink-0">
          <h2 className="text-lg font-semibold text-gray-900">{title}</h2>
          <button 
            onClick={onClose}
            className="p-2 text-gray-400 hover:text-gray-600 hover:bg-gray-100 rounded-full transition-colors"
          >
            <X className="w-5 h-5" />
          </button>
        </div>
        <div className="p-4 overflow-y-auto">
          {children}
        </div>
      </div>
    </div>
  );
}
EOF

echo 'Все файлы успешно созданы!'