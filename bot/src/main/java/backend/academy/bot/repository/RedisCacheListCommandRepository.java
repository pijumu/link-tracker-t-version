package backend.academy.bot.repository;

import backend.academy.dto.dto.ListLinksResponse;
import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.Duration;
import lombok.RequiredArgsConstructor;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Repository;

@Repository
@RequiredArgsConstructor
public class RedisCacheListCommandRepository {
    public static final String LIST_CACHE_PREFIX = "list:";
    private final StringRedisTemplate redisTemplate;
    private final ObjectMapper objectMapper;

    public void put(Long chatId, ListLinksResponse response) {
        try {
            redisTemplate.opsForValue().set(LIST_CACHE_PREFIX + chatId,
                    objectMapper.writeValueAsString(response), Duration.ofSeconds(30));
        } catch (JsonProcessingException e) {
            throw new IllegalStateException("Cannot serialize links", e);
        }
    }

    public ListLinksResponse get(Long chatId) {
        String json = redisTemplate.opsForValue().get(LIST_CACHE_PREFIX + chatId);
        if (json == null) return null;
        try {
            return objectMapper.readValue(json, ListLinksResponse.class);
        } catch (JsonProcessingException e) {
            invalidate(chatId);
            return null;
        }
    }

    public void invalidate(Long chatId) {
        redisTemplate.delete(LIST_CACHE_PREFIX + chatId);
    }
}
