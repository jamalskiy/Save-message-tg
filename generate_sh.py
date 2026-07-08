import os

def create_script():
    output = []
    output.append("#!/bin/bash")
    output.append("echo 'Начинаем установку SpyGram...'")
    output.append("mkdir -p spygram_project/backend_bot")
    output.append("mkdir -p spygram_project/deploy_config")
    output.append("mkdir -p spygram_project/frontend/src/components")
    output.append("mkdir -p spygram_project/frontend/src/data")
    output.append("mkdir -p spygram_project/frontend/src/lib")
    output.append("cd spygram_project")
    output.append("")

    files_to_copy = [
        "deploy_config/docker-compose.yml",
        "deploy_config/nginx.conf",
        "backend_bot/requirements.txt",
        "backend_bot/Dockerfile",
        "backend_bot/models.py",
        "backend_bot/handlers.py",
        "backend_bot/database.py",
        "backend_bot/utils.py",
        "backend_bot/main.py",
        "package.json",
        "tsconfig.json",
        "vite.config.ts",
        "index.html",
        "src/App.tsx",
        "src/main.tsx",
        "src/index.css",
        "src/types.ts",
        "src/lib/utils.ts",
        "src/data/mock.ts",
        "src/components/FeedTab.tsx",
        "src/components/ChatsTab.tsx",
        "src/components/SettingsTab.tsx",
        "src/components/DiffViewer.tsx",
        "src/components/Modal.tsx",
    ]

    for fpath in files_to_copy:
        if os.path.exists(fpath):
            dest = fpath if ("backend" in fpath or "deploy" in fpath) else f"frontend/{fpath}"
            output.append(f"echo 'Создаю {dest}...'")
            output.append(f"cat << 'EOF' > {dest}")
            with open(fpath, "r", encoding="utf-8") as f:
                content = f.read()
                # Escape things if necessary, but with 'EOF' literal, bash won't expand variables inside it.
                output.append(content.rstrip())
            output.append("EOF")
            output.append("")

    output.append("echo 'Все файлы успешно созданы!'")
    
    with open("setup_spygram.sh", "w", encoding="utf-8") as f:
        f.write("\n".join(output))

create_script()
