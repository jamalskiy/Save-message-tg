import base64

with open('final_update.b64', 'r') as f:
    b64_data = f.read()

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
sudo systemctl restart nginx

echo "Перезапуск контейнеров бота с полной пересборкой..."
cd ~/Save-message-tg/spygram_project
docker-compose -f deploy_config/docker-compose.yml build --no-cache bot
docker-compose -f deploy_config/docker-compose.yml up -d --force-recreate bot

echo "Готово! Моковые данные убраны, бот пересобран."
"""

with open('run_on_vps.sh', 'w') as f:
    f.write(sh_script)
