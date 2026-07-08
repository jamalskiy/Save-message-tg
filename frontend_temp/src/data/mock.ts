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
