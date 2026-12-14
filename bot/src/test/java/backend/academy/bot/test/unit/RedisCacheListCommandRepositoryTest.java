package backend.academy.bot.test.unit;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;

import backend.academy.bot.repository.RedisCacheListCommandRepository;
import backend.academy.dto.dto.LinkResponse;
import backend.academy.dto.dto.ListLinksResponse;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.Duration;
import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;

class RedisCacheListCommandRepositoryTest {
    private final StringRedisTemplate redis = mock(StringRedisTemplate.class);
    @SuppressWarnings("unchecked")
    private final ValueOperations<String, String> values = mock(ValueOperations.class);
    private final ObjectMapper mapper = new ObjectMapper();
    private final RedisCacheListCommandRepository repository = new RedisCacheListCommandRepository(redis, mapper);

    @BeforeEach
    void setup() {
        when(redis.opsForValue()).thenReturn(values);
    }

    @Test
    void cachedRecordsRoundTripWithBoundedLifetime() {
        var links = new ListLinksResponse(
                List.of(new LinkResponse(1L, "https://github.com/a/b", List.of(), List.of("java"))), 1);
        repository.put(1L, links);
        var serialized = ArgumentCaptor.forClass(String.class);
        verify(values).set(eq("list:1"), serialized.capture(), eq(Duration.ofSeconds(30)));
        when(values.get("list:1")).thenReturn(serialized.getValue());
        assertEquals(links, repository.get(1L));
    }

    @Test
    void malformedOrOldCacheIsInvalidated() {
        when(values.get("list:1")).thenReturn("invalid-json");
        assertNull(repository.get(1L));
        verify(redis).delete("list:1");
    }

    @Test
    void missingCacheReturnsNull() {
        assertNull(repository.get(1L));
    }

    @Test
    void invalidateDeletesOnlyThatChatsKey() {
        repository.invalidate(7L);
        verify(redis).delete("list:7");
    }
}
