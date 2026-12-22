package com.sevalink.sevalinkbackend.service;

import com.sevalink.sevalinkbackend.model.*;
import com.sevalink.sevalinkbackend.repository.*;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class JobPostServiceTest {

    @Mock private JobPostRepository jobPostRepository;
    @Mock private JobTimelineRepository jobTimelineRepository;
    @Mock private UserRepository userRepository;
    @Mock private WorkerRepository workerRepository;
    @Mock private CategoryRepository categoryRepository;
    @Mock private QuotationRepository quotationRepository;
    @Mock private NotificationRepository notificationRepository;
    @Mock private ComplaintRepository complaintRepository;

    @InjectMocks
    private JobPostService jobPostService;

    @Test
    void updateTimelineCompletedDoesNotDoubleIncrementAlreadyCompletedJob() {
        User client = new User();
        client.setId(1L);
        client.setFullName("Client User");

        JobPost job = new JobPost();
        job.setId(10L);
        job.setTitle("Fix wiring");
        job.setStatus("COMPLETED");
        job.setClient(client);

        when(jobPostRepository.findById(10L)).thenReturn(Optional.of(job));
        when(jobTimelineRepository.save(any(JobTimeline.class))).thenAnswer(i -> i.getArgument(0));

        jobPostService.updateTimeline(10L, "COMPLETED", "Duplicate completion event");

        verify(workerRepository, never()).save(any(Worker.class));
        assertEquals("COMPLETED", job.getStatus());
    }
}
