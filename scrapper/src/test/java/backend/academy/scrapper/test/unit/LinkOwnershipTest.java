package backend.academy.scrapper.test.unit;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.*;

import backend.academy.dto.dto.UpdateTagsRequest;
import backend.academy.scrapper.domain.LinkRepository;
import backend.academy.scrapper.domain.UrlRepository;
import backend.academy.scrapper.domain.dto.LinkDto;
import backend.academy.scrapper.exception.NoSuchLinkException;
import backend.academy.scrapper.service.UrlParserService;
import backend.academy.scrapper.service.data.LinkService;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.Test;

class LinkOwnershipTest {
    @Test
    void cannotEditAnotherChatsLink() {
        LinkRepository repository = mock(LinkRepository.class);
        when(repository.findAllByChatId(7L)).thenReturn(List.of());
        LinkService service = new LinkService(mock(UrlParserService.class), repository, mock(UrlRepository.class));
        assertThrows(NoSuchLinkException.class,
                () -> service.updateLinkTags(7L, 123L, new UpdateTagsRequest(List.of("changed"))));
        verify(repository, never()).updateTagsByLinkId(anyLong(), any());
    }

    @Test
    void ownerCanEditTags() {
        LinkRepository repository = mock(LinkRepository.class);
        LinkDto link = new LinkDto(123L, "https://github.com/a/b", List.of(), List.of("changed"));
        when(repository.findAllByChatId(7L)).thenReturn(List.of(link));
        when(repository.updateTagsByLinkId(123L, List.of("changed"))).thenReturn(Optional.of(link));
        LinkService service = new LinkService(mock(UrlParserService.class), repository, mock(UrlRepository.class));
        service.updateLinkTags(7L, 123L, new UpdateTagsRequest(List.of("changed")));
        verify(repository).updateTagsByLinkId(123L, List.of("changed"));
    }
}
