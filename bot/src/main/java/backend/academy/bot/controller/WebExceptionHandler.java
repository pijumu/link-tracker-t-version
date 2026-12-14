package backend.academy.bot.controller;

import java.util.Map;
import org.springframework.context.annotation.Profile;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.client.RestClientResponseException;

@RestControllerAdvice(assignableTypes = WebController.class)
@Profile("web")
public class WebExceptionHandler {
    @ExceptionHandler(RestClientResponseException.class)
    public ResponseEntity<Map<String, String>> upstream(RestClientResponseException e) {
        String message = switch (e.getStatusCode().value()) {
            case 400 -> "Проверьте ссылку и теги";
            case 404 -> "Ссылка не найдена";
            case 409 -> "Ссылка уже добавлена";
            default -> "Сервис ссылок временно недоступен";
        };
        return ResponseEntity.status(e.getStatusCode()).body(Map.of("message", message));
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<Map<String, String>> validation(MethodArgumentNotValidException e) {
        return ResponseEntity.badRequest().body(Map.of("message", "Нужна ссылка GitHub или Stack Overflow; до 3 тегов по 50 символов"));
    }

    @ExceptionHandler(Exception.class)
    public ResponseEntity<Map<String, String>> unavailable(Exception e) {
        return ResponseEntity.status(503).body(Map.of("message", "Зависимость недоступна. Проверьте состояние сервисов."));
    }
}
