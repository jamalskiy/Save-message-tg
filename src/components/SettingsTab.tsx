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
