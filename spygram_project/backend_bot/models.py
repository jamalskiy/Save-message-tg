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
