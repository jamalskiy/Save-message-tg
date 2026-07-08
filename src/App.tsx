import { useState, useEffect } from 'react';
import { Activity, MessageSquare, Settings, Bot } from 'lucide-react';
import { FeedTab } from './components/FeedTab';
import { ChatsTab } from './components/ChatsTab';
import { SettingsTab } from './components/SettingsTab';
import { cn } from './lib/utils';

type Tab = 'feed' | 'chats' | 'settings';

export default function App() {
  const [activeTab, setActiveTab] = useState<Tab>('feed');
  const [isTelegram, setIsTelegram] = useState<boolean | null>(null);
  const [tgUser, setTgUser] = useState<any>(null);

  useEffect(() => {
    const tg = (window as any).Telegram?.WebApp;
    // Проверка initData или initDataUnsafe, чтобы убедиться, что открыто в ТГ
    if (tg && tg.initData) {
      tg.ready();
      tg.expand();
      tg.setHeaderColor('bg_color');
      setIsTelegram(true);
      if (tg.initDataUnsafe?.user) {
        setTgUser(tg.initDataUnsafe.user);
      }
    } else {
      setIsTelegram(false);
    }
  }, []);

  if (isTelegram === null) {
    return <div className="min-h-[100dvh] flex items-center justify-center bg-gray-50 text-gray-400">Загрузка...</div>;
  }

  if (!isTelegram) {
    return (
      <div className="min-h-[100dvh] flex flex-col items-center justify-center bg-gray-50 p-6 text-center">
        <div className="bg-white p-8 rounded-3xl shadow-xl max-w-sm w-full border border-gray-100 flex flex-col items-center">
          <div className="w-20 h-20 bg-blue-100 text-blue-600 rounded-full flex items-center justify-center mb-6">
            <Bot className="w-10 h-10" />
          </div>
          <h1 className="text-2xl font-bold text-gray-900 mb-3">Доступно только в Telegram</h1>
          <p className="text-gray-500 mb-8 text-sm">
            Откройте это приложение через нашего бота в Telegram, чтобы получить доступ к своим чатам и настройкам.
          </p>
          <a
            href="https://t.me/SpyGramApp_bot" 
            className="w-full bg-blue-600 text-white font-medium py-3 px-6 rounded-xl hover:bg-blue-700 transition-colors inline-block"
          >
            Перейти к боту
          </a>
        </div>
      </div>
    );
  }

  return (
    <div className="min-h-[100dvh] pb-[80px] bg-white relative max-w-md mx-auto shadow-2xl border-x border-gray-100">
      
      <main>
        {activeTab === 'feed' && <FeedTab tgUser={tgUser} />}
        {activeTab === 'chats' && <ChatsTab tgUser={tgUser} />}
        {activeTab === 'settings' && <SettingsTab tgUser={tgUser} />}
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

