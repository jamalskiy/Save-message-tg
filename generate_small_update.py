import base64

with open('update_small.tar.gz', 'rb') as f:
    b64_data = base64.b64encode(f.read()).decode('utf-8')

sh_script = f"""#!/bin/bash
set -e

# Переходим в директорию проекта
cd ~/Save-message-tg/spygram_project

echo "Обновление исходных файлов..."
# Декодируем и распаковываем
echo "{b64_data}" | base64 -d > update.tar.gz
tar -xzf update.tar.gz -C frontend src/App.tsx src/components/FeedTab.tsx src/components/ChatsTab.tsx src/components/SettingsTab.tsx
tar -xzf update.tar.gz backend_bot/handlers.py
rm update.tar.gz

echo "Сборка Frontend..."
cd frontend
npm run build

echo "Копирование файлов в Nginx..."
sudo cp -r dist/* /var/www/nexsusapp.ru/html/

echo "Перезапуск контейнеров бота..."
cd ~/Save-message-tg/spygram_project
docker-compose -f deploy_config/docker-compose.yml up -d --build bot

echo "Готово! Изменения применены. Проверьте сайт и бота."
"""

with open('apply_update.sh', 'w') as f:
    f.write(sh_script)
