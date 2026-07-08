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
