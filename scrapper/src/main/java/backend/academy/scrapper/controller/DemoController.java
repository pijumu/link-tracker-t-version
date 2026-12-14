package backend.academy.scrapper.controller;

import backend.academy.dto.dto.LinkUpdateDto;
import backend.academy.scrapper.service.data.LinkService;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.concurrent.TimeUnit;
import lombok.RequiredArgsConstructor;
import org.springframework.context.annotation.Profile;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.kafka.support.KafkaHeaders;
import org.springframework.messaging.support.MessageBuilder;
import org.springframework.web.bind.annotation.*;

@RestController
@Profile("demo")
@RequestMapping("/demo")
@RequiredArgsConstructor
public class DemoController {
    private final LinkService links;
    private final KafkaTemplate<Long, byte[]> kafka;

    @PostMapping("/events/{id}")
    public Map<String, Object> event(@PathVariable Long id) throws Exception {
        var link = links.getLinks(1L).links().stream().filter(item -> item.id().equals(id))
                .findFirst().orElseThrow(() -> new backend.academy.scrapper.exception.NoSuchLinkException("Ссылка не найдена"));
        var payload = new LinkUpdateDto(id, link.url(),
                "Тестовое обновление: " + link.url() + " (" + Instant.now() + ")", List.of(1L));
        var result = kafka.send(MessageBuilder.withPayload(payload)
                .setHeader(KafkaHeaders.TOPIC, "link-update")
                .setHeader(KafkaHeaders.KEY, id).build()).get(20, TimeUnit.SECONDS);
        return Map.of("published", true, "partition", result.getRecordMetadata().partition(),
                "offset", result.getRecordMetadata().offset());
    }
}
