import React, { useState } from 'react';
import { mockFeedEvents } from '../data/mock';
import { FeedEvent } from '../types';
import { DiffViewer } from './DiffViewer';
import { formatTime } from '../lib/utils';
import { Modal } from './Modal';
import { Trash2, Edit2, Clock, Activity } from 'lucide-react';

export function FeedTab({ tgUser }: { tgUser?: any }) {
  const [selectedEvent, setSelectedEvent] = useState<FeedEvent | null>(null);

  // Use empty list if real user (waiting for API integration) or mock data for dev
  const feedEvents = tgUser ? [] : mockFeedEvents;

  return (
    <div className="pb-24 min-h-[100dvh] bg-gray-50">
      <header className="sticky top-0 z-30 bg-white/80 backdrop-blur-md border-b border-gray-100 px-4 py-4">
        <h1 className="text-2xl font-bold text-gray-900 tracking-tight">Лента изменений</h1>
      </header>

      {feedEvents.length === 0 ? (
        <div className="flex flex-col items-center justify-center pt-24 px-6 text-center">
          <div className="w-20 h-20 bg-blue-50 text-blue-300 rounded-full flex items-center justify-center mb-4">
            <Activity className="w-10 h-10" />
          </div>
          <h2 className="text-lg font-semibold text-gray-900 mb-2">Здесь пока пусто</h2>
          <p className="text-gray-500 text-sm max-w-[250px]">
            Как только бот зафиксирует удаленное или измененное сообщение, оно появится здесь.
          </p>
        </div>
      ) : (
        <div className="p-4 space-y-4">
          {feedEvents.map((event) => (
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
      )}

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
