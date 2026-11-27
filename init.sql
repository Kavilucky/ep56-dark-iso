-- Воронка лидов (эпизод 56, пример, не запускался на живом PostgreSQL).
-- Сначала заявка попадает сюда, и только после кнопки менеджера уходит в CRM. Дубли гасят уникальные индексы.

CREATE TABLE IF NOT EXISTS leads (
    id                    bigserial PRIMARY KEY,
    created_at            timestamptz NOT NULL DEFAULT now(),
    source                text   NOT NULL CHECK (source IN ('telegram', 'site')),
    chat_id               bigint NOT NULL,                       -- кому показать карточку
    source_text           text   NOT NULL,                       -- заявка как пришла
    name                  text   NOT NULL DEFAULT '',
    phone                 text   CHECK (phone IS NULL OR phone ~ '^\+[0-9]{11,15}$'),
    email                 text   CHECK (email IS NULL OR email = lower(email) AND email LIKE '%_@_%.__%'),
    budget_rub            bigint CHECK (budget_rub IS NULL OR budget_rub > 0),
    summary               text   NOT NULL DEFAULT '',            -- суть по версии модели
    flags                 jsonb  NOT NULL DEFAULT '[]',          -- что проверить человеку
    status                text   NOT NULL CHECK (status IN ('pending', 'sending', 'created', 'rejected', 'invalid', 'failed')),
    decided_by            text,
    decided_at            timestamptz,
    twenty_person_id      text,
    twenty_opportunity_id text,
    result                jsonb,
    -- вторая линия проверки: в работу идёт только заявка с контактом
    CONSTRAINT contact_required CHECK (status IN ('invalid', 'rejected') OR phone IS NOT NULL OR email IS NOT NULL)
);

-- Дедупликация: один действующий клиент на телефон и на почту. Отклонённые, бракованные и неудачные записи не мешают прислать заявку снова.
CREATE UNIQUE INDEX IF NOT EXISTS leads_phone_uniq ON leads (phone) WHERE phone IS NOT NULL AND status IN ('pending', 'sending', 'created');
CREATE UNIQUE INDEX IF NOT EXISTS leads_email_uniq ON leads (email) WHERE email IS NOT NULL AND status IN ('pending', 'sending', 'created');
CREATE INDEX IF NOT EXISTS leads_status_idx ON leads (status, created_at);

-- Повторное обращение уже заведённого клиента считается дублем: менеджер видит номер прежней заявки.
-- Если сценарий упал во время записи в CRM, заявка осталась в статусе sending. Сначала проверьте Twenty, затем:
-- UPDATE leads SET status = 'failed' WHERE status = 'sending' AND decided_at < now() - interval '15 minutes';
