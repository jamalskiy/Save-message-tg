import base64

with open('spygram_update.b64', 'r') as f:
    b64_data = f.read().replace('\n', '')

sh_script = f"""#!/bin/bash
set -e
cd ~/Save-message-tg/spygram_project

echo "Обновление файлов..."

# Декодируем и распаковываем
echo "{b64_data}" | base64 -d > update.tar.gz
tar -xzf update.tar.gz
rm update.tar.gz

echo "Сборка Frontend..."
cd frontend
npm install
npm run build

echo "Копирование файлов в Nginx..."
sudo rm -rf /var/www/nexsusapp.ru/html/*
sudo cp -r dist/* /var/www/nexsusapp.ru/html/

echo "Перезапуск Nginx..."
sudo systemctl restart nginx

echo "Перезапуск контейнеров бота..."
cd ~/Save-message-tg/spygram_project
docker-compose -f deploy_config/docker-compose.yml up -d --build

echo "Готово! Изменения применены. Проверьте сайт и бота."
"""

with open('update_spygram.sh', 'w') as f:
    f.write(sh_script)
