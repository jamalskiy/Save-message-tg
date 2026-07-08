import React, { useState } from 'react';
import { mockChats } from '../data/mock';
import { Chat, Message } from '../types';
import { formatTime, cn } from '../lib/utils';
import { ArrowLeft, MoreHorizontal, History, Info, MessageSquareOff } from 'lucide-react';
import { Modal } from './Modal';
import { DiffViewer } from './DiffViewer';

export function ChatsTab({ tgUser }: { tgUser?: any }) {
  const [activeChat, setActiveChat] = useState<Chat | null>(null);

  if (activeChat) {
    return <ChatDetailView chat={activeChat} onBack={() => setActiveChat(null)} />;
  }

  // Use empty list if real user (waiting for API integration) or mock data for dev
  const chats = tgUser ? [] : mockChats;

  return (
    <div className="pb-24 min-h-[100dvh] bg-gray-50">
      <header className="sticky top-0 z-30 bg-white/80 backdrop-blur-md border-b border-gray-100 px-4 py-4">
        <h1 className="text-2xl font-bold text-gray-900 tracking-tight">Чаты</h1>
      </header>

      {chats.length === 0 ? (
        <div className="flex flex-col items-center justify-center pt-24 px-6 text-center">
          <div className="w-20 h-20 bg-blue-50 text-blue-300 rounded-full flex items-center justify-center mb-4">
            <MessageSquareOff className="w-10 h-10" />
          </div>
          <h2 className="text-lg font-semibold text-gray-900 mb-2">Нет отслеживаемых чатов</h2>
          <p className="text-gray-500 text-sm max-w-[250px]">
            Вы еще не добавили бота в чаты или каналы. Добавьте бота, чтобы он начал собирать историю сообщений.
          </p>
        </div>
      ) : (
        <div className="divide-y divide-gray-100 bg-white">
          {chats.map((chat) => {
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
      )}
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
