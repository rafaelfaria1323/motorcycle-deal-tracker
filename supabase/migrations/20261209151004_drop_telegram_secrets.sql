-- The Telegram bot's Vault secrets go (N.223). Nothing has read them since
-- N.114 (20261116120000_admin_notices.sql), which dropped send_telegram():
-- the admins' warnings reach their devices as notifications instead. A
-- secret no code uses is only something to leak. The bot itself is deleted
-- in Telegram by hand (BotFather), if Rafael wants it gone.
delete from vault.secrets
where name in ('telegram_bot_token', 'telegram_chat_id');
