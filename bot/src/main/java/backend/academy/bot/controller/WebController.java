package backend.academy.bot.controller;

import backend.academy.bot.scrapper.ChatScrapperClient;
import backend.academy.bot.service.data.LinkScrapperService;
import backend.academy.dto.dto.AddLinkRequest;
import backend.academy.dto.dto.ListLinksResponse;
import backend.academy.dto.dto.RemoveLinkRequest;
import backend.academy.dto.dto.UpdateTagsRequest;
import jakarta.validation.Valid;
import java.util.List;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import org.springframework.context.annotation.Profile;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.web.bind.annotation.*;

/** A single local demo workspace. No arbitrary chat id is accepted from a browser. */
@RestController
@Profile("web")
@RequestMapping("/web")
@RequiredArgsConstructor
public class WebController {
    private static final long WORKSPACE = 1L;
    private final ChatScrapperClient chats;
    private final LinkScrapperService links;
    private final StringRedisTemplate redis;

    @org.springframework.beans.factory.annotation.Value("${app.scrapper.url}")
    private String scrapperUrl;

    @PostMapping("/events/{id}")
    public Map<?, ?> event(@PathVariable Long id) {
        return org.springframework.web.client.RestClient.create(scrapperUrl).post()
                .uri("/demo/events/{id}", id).retrieve().body(Map.class);
    }

    @GetMapping("/hello")
    public Map<String, String> hello() {
        return Map.of("message", "Hello from Link Tracker", "service", "bot-web");
    }

    @PostMapping("/workspace")
    public void register() {
        if (!chats.isRegisteredChat(WORKSPACE)) chats.registerChat(WORKSPACE);
    }

    @GetMapping("/links")
    public ListLinksResponse list(@RequestParam(required = false) List<String> tags) {
        return links.getLinks(WORKSPACE, tags);
    }

    @PostMapping("/links")
    public void add(@Valid @RequestBody AddLinkRequest request) {
        links.addLink(WORKSPACE, request);
    }

    @PutMapping("/links/{id}/tags")
    public void tags(@PathVariable Long id, @Valid @RequestBody UpdateTagsRequest request) {
        links.updateLinkTags(WORKSPACE, id, request);
    }

    @DeleteMapping("/links")
    public void remove(@RequestBody RemoveLinkRequest request) {
        links.removeLink(WORKSPACE, request);
    }

    @GetMapping("/notifications")
    public List<String> notifications() {
        return redis.opsForList().range("notifications:" + WORKSPACE, 0, 99);
    }

    @GetMapping("/cache")
    public Map<String, Object> cache() {
        Long ttl = redis.getExpire("list:" + WORKSPACE);
        return Map.of("present", ttl != null && ttl >= 0, "ttlSeconds", ttl == null ? -2 : ttl);
    }
}
