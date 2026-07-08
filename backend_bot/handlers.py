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
