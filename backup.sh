#!/usr/bin/env bash
# Резервная копия: база заявок и сценариев n8n, база CRM Twenty, файлы CRM и настройки. Правило 3-2-1: 3 копии, 2 носителя, 1 вне сервера.
# В архиве .env с ключами шифрования: без них данные из копии не расшифровать. Храните копии закрытыми. Не удаляйте оригиналы, пока восстановление не проверено.
# Ночной запуск по cron (пример): 30 3 * * * cd /opt/lead-funnel && bash backup.sh >> backup.log 2>&1
set -euo pipefail
cd "$(dirname "$0")"
[ -f .env ] || { echo "нет файла .env рядом со скриптом"; exit 1; }
set -a; . ./.env; set +a
STAMP="$(date +%Y%m%d_%H%M%S)"
OUT="${BACKUP_DIR:-./backups}"
mkdir -p "$OUT"
docker compose exec -T postgres pg_dump -U "$POSTGRES_USER" "$POSTGRES_DB" | gzip > "$OUT/leads_${STAMP}.sql.gz"
docker compose exec -T twenty-db pg_dump -U postgres default | gzip > "$OUT/crm_${STAMP}.sql.gz"
docker compose exec -T twenty tar czf - -C /app/packages/twenty-server .local-storage > "$OUT/crm_files_${STAMP}.tar.gz"
tar czf "$OUT/config_${STAMP}.tar.gz" .env docker-compose.yml init.sql
find "$OUT" -name '*.gz' -mtime +14 -print   # только показывает копии старше 14 дней; удаляйте вручную после проверки восстановления
ls -lh "$OUT"/*"${STAMP}"*
echo "Готово. Скопируйте файлы из $OUT на второй носитель и вне сервера, затем проверьте восстановление на тестовой машине."
