package backend.academy.bot.service;

import com.pengrad.telegrambot.TelegramBot;
import com.pengrad.telegrambot.request.SendMessage;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
public class MessageSenderService {
    private final TelegramBot bot;
    private final org.springframework.data.redis.core.StringRedisTemplate redis;

    @org.springframework.beans.factory.annotation.Value("${app.telegram-enabled:true}")
    private boolean telegramEnabled = true;

    public void sendMessage(String message, Long chatId) {
        if (telegramEnabled) {
            bot.execute(new SendMessage(chatId, message));
        } else {
            String key = "notifications:" + chatId;
            redis.opsForList().leftPush(key, java.time.Instant.now() + " | " + message);
            redis.opsForList().trim(key, 0, 99);
            redis.expire(key, java.time.Duration.ofDays(7));
        }
    }
}
