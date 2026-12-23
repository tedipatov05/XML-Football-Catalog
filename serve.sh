#!/bin/sh
# Стартира локален статичен уеб сървър (нужен е, защото браузърите блокират
# AJAX заявки към file://). Няма build стъпка – XSLT се изпълнява в браузъра.
PORT="${1:-8000}"
cd "$(dirname "$0")" || exit 1
echo "Каталогът е достъпен на http://localhost:$PORT/  (Ctrl+C за спиране)"
exec python3 -m http.server "$PORT" --bind 127.0.0.1
