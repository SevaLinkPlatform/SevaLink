package com.sevalink.sevalinkbackend.service;

import com.sevalink.sevalinkbackend.dto.ClientDashboardResponse;
import com.sevalink.sevalinkbackend.dto.ClientJobDto;
import com.sevalink.sevalinkbackend.dto.WorkerCockpitDto;
import com.sevalink.sevalinkbackend.dto.WorkerProfileDto;
import com.sevalink.sevalinkbackend.model.Category;
import com.sevalink.sevalinkbackend.model.JobPost;
import com.sevalink.sevalinkbackend.model.JobTimeline;
import com.sevalink.sevalinkbackend.model.Notification;
import com.sevalink.sevalinkbackend.model.Quotation;
import com.sevalink.sevalinkbackend.model.User;
import com.sevalink.sevalinkbackend.model.UserRole;
import com.sevalink.sevalinkbackend.model.Worker;
import com.sevalink.sevalinkbackend.model.WorkerStatus;
import com.sevalink.sevalinkbackend.repository.CategoryRepository;
import com.sevalink.sevalinkbackend.repository.ComplaintRepository;
import com.sevalink.sevalinkbackend.repository.JobPostRepository;
import com.sevalink.sevalinkbackend.repository.JobTimelineRepository;
import com.sevalink.sevalinkbackend.repository.NotificationRepository;
import com.sevalink.sevalinkbackend.repository.QuotationRepository;
import com.sevalink.sevalinkbackend.repository.UserRepository;
import com.sevalink.sevalinkbackend.repository.WorkerRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class BackendRedesignSupportTest {

    @Mock private WorkerRepository workerRepository;
    @Mock private CategoryRepository categoryRepository;
    @Mock private UserRepository userRepository;
    @Mock private QuotationRepository quotationRepository;
    @Mock private JobTimelineRepository jobTimelineRepository;
    @Mock private JobPostRepository jobPostRepository;
    @Mock private NotificationRepository notificationRepository;
    @Mock private ComplaintRepository complaintRepository;

    @InjectMocks
    private ClientDashboardService clientDashboardService;

    @InjectMocks
    private JobPostService jobPostService;

    @InjectMocks
    private WorkerService workerService;

    @Test
    void clientDashboardPopulatesRateTypeLocationAndHaversineDistance() {
        User user = new User();
        user.setId(10L);
        user.setFullName("Sunil Perera");
        user.setLocation("Dehiwala, Colombo");
        user.setProfileImageUrl("/api/public/uploads/sunil.jpg");

        Category category = new Category();
        category.setId(1L);
        category.setName("Plumbing");

        Worker worker = new Worker();
        worker.setId(5L);
        worker.setUser(user);
        worker.setCategory(category);
        worker.setHourlyRate(1800.0);
        worker.setRateType("PER_TASK");
        worker.setRating(4.9);
        worker.setTotalReviews(12);
        worker.setStatus(WorkerStatus.VERIFIED);
        worker.setIsAvailable(true);
        worker.setLatitude(6.8511);
        worker.setLongitude(79.8659);

        when(workerRepository.findTop10ByIsAvailableTrueAndStatusOrderByRatingDesc(WorkerStatus.VERIFIED))
                .thenReturn(List.of(worker));

        ClientDashboardResponse withCoords = clientDashboardService.getDashboardData(6.9271, 79.8612);
        assertEquals(1, withCoords.getTopWorkers().size());
        WorkerProfileDto dto = withCoords.getTopWorkers().get(0);
        assertEquals("PER_TASK", dto.getRateType());
        assertEquals("Dehiwala, Colombo", dto.getLocation());
        assertEquals(6.8511, dto.getLatitude());
        assertEquals(79.8659, dto.getLongitude());
        assertNotNull(dto.getDistanceKm());
        assertTrue(dto.getDistanceKm() > 5.0 && dto.getDistanceKm() < 12.0);

        ClientDashboardResponse withoutCoords = clientDashboardService.getDashboardData(0.0, 0.0);
        assertNull(withoutCoords.getTopWorkers().get(0).getDistanceKm());
    }

    @Test
    void createJobSendsDirectInvitationWithoutDuplicateNearbyNotification() {
        User workerUser = new User();
        workerUser.setId(22L);
        workerUser.setFullName("Kamal Silva");
        workerUser.setRole(UserRole.WORKER);

        Worker invitedWorker = new Worker();
        invitedWorker.setId(7L);
        invitedWorker.setUser(workerUser);

        JobPost post = new JobPost();
        post.setId(100L);
        post.setTitle("Rewire kitchen panel");
        post.setLatitude(6.9271);
        post.setLongitude(79.8612);
        post.setInvitedWorkerId(7L);

        when(jobPostRepository.save(any(JobPost.class))).thenAnswer(inv -> inv.getArgument(0));
        when(jobTimelineRepository.save(any(JobTimeline.class))).thenAnswer(inv -> inv.getArgument(0));
        when(workerRepository.findNearbyWorkers(6.9271, 79.8612, 15.0)).thenReturn(List.of(invitedWorker));
        when(workerRepository.findById(7L)).thenReturn(Optional.of(invitedWorker));

        jobPostService.createJob(post);

        // Already notified by nearby search, so only 1 notification should be saved
        verify(notificationRepository, times(1)).save(any(Notification.class));
    }

    @Test
    void getClientJobsWithQuotesPopulatesQuotePreviewsAndTimeline() {
        User w1User = new User();
        w1User.setFullName("Worker One");
        w1User.setProfileImageUrl("a1.png");
        Worker w1 = new Worker();
        w1.setId(1L);
        w1.setUser(w1User);

        User w2User = new User();
        w2User.setFullName("Worker Two");
        Worker w2 = new Worker();
        w2.setId(2L);
        w2.setUser(w2User);

        Quotation q1 = new Quotation();
        q1.setProposedPrice(2500.0);
        q1.setStatus("ACCEPTED");
        q1.setWorker(w1);

        Quotation q2 = new Quotation();
        q2.setProposedPrice(3200.0);
        q2.setStatus("PENDING");
        q2.setWorker(w2);

        JobPost job = new JobPost();
        job.setId(55L);
        job.setTitle("Install ceiling fan");
        job.setStatus("ASSIGNED");
        job.setPhotos("fan1.jpg,fan2.jpg");

        LocalDateTime startedAt = LocalDateTime.now().minusHours(1);
        JobTimeline t1 = new JobTimeline();
        t1.setStatus("JOB_STARTED");
        t1.setUpdatedAt(startedAt);

        when(jobPostRepository.findByClientIdAndStatusNotOrderByCreatedAtDesc(9L, "DELETED"))
                .thenReturn(List.of(job));
        when(quotationRepository.findByJobPostIdOrderByProposedPriceAsc(55L))
                .thenReturn(List.of(q1, q2));
        when(jobTimelineRepository.findByJobPostIdOrderByUpdatedAtAsc(55L))
                .thenReturn(List.of(t1));

        List<ClientJobDto> result = jobPostService.getClientJobsWithQuotes(9L, "ALL");
        assertEquals(1, result.size());
        ClientJobDto dto = result.get(0);
        assertEquals("fan1.jpg,fan2.jpg", dto.getPhotos());
        assertEquals(2500.0, dto.getLowestQuotePrice());
        assertEquals(List.of("Worker One", "Worker Two"), dto.getQuoteWorkerNames());
        assertEquals(List.of("a1.png", ""), dto.getQuoteWorkerAvatars());
        assertEquals(2500.0, dto.getAgreedPrice());
        assertEquals(1L, dto.getAssignedWorkerId());
        assertEquals("Worker One", dto.getAssignedWorkerName());
        assertEquals("a1.png", dto.getAssignedWorkerAvatar());
        assertEquals("JOB_STARTED", dto.getLatestTimelineStatus());
        assertEquals(startedAt, dto.getJobStartedAt());
    }

    @Test
    void workerCockpitComputesWeeklyEarningsAndActiveJob() {
        User workerUser = new User();
        workerUser.setId(30L);
        workerUser.setFullName("Nadeesha Silva");
        workerUser.setEmail("nadeesha@sevalink.com");
        workerUser.setLocation("Negombo");

        Category cat = new Category();
        cat.setId(3L);
        cat.setName("Carpentry");

        Worker worker = new Worker();
        worker.setId(12L);
        worker.setUser(workerUser);
        worker.setCategory(cat);
        worker.setStatus(WorkerStatus.VERIFIED);
        worker.setIsAvailable(true);
        worker.setHourlyRate(1500.0);
        worker.setRateType("PER_HOUR");
        worker.setRating(4.8);
        worker.setTotalReviews(15);
        worker.setTotalJobs(4);

        JobPost completedToday = new JobPost();
        completedToday.setId(201L);
        completedToday.setStatus("COMPLETED");
        completedToday.setCreatedAt(LocalDateTime.now());
        Quotation qToday = new Quotation();
        qToday.setJobPost(completedToday);
        qToday.setStatus("ACCEPTED");
        qToday.setProposedPrice(3000.0);
        qToday.setCreatedAt(LocalDateTime.now());

        JobPost completedTwoDaysAgo = new JobPost();
        completedTwoDaysAgo.setId(202L);
        completedTwoDaysAgo.setStatus("COMPLETED");
        completedTwoDaysAgo.setBudgetMin(2000.0);
        completedTwoDaysAgo.setCreatedAt(LocalDateTime.now().minusDays(2));
        Quotation qTwoDaysAgo = new Quotation();
        qTwoDaysAgo.setJobPost(completedTwoDaysAgo);
        qTwoDaysAgo.setStatus("ACCEPTED");
        qTwoDaysAgo.setProposedPrice(null);
        qTwoDaysAgo.setCreatedAt(LocalDateTime.now().minusDays(2));

        JobPost ongoing = new JobPost();
        ongoing.setId(203L);
        ongoing.setTitle("Door hinge repair");
        ongoing.setLocationName("Ja-Ela");
        ongoing.setStatus("ASSIGNED");
        Quotation qOngoing = new Quotation();
        qOngoing.setJobPost(ongoing);
        qOngoing.setStatus("ACCEPTED");
        qOngoing.setProposedPrice(1750.0);

        when(userRepository.findByEmail("nadeesha@sevalink.com")).thenReturn(Optional.of(workerUser));
        when(workerRepository.findByUserId(30L)).thenReturn(Optional.of(worker));
        when(quotationRepository.findByWorkerIdOrderByCreatedAtDesc(12L))
                .thenReturn(List.of(qOngoing, qToday, qTwoDaysAgo));
        when(jobTimelineRepository.findByJobPostIdOrderByUpdatedAtAsc(203L)).thenReturn(List.of());
        when(jobTimelineRepository.findByJobPostIdOrderByUpdatedAtAsc(201L)).thenReturn(List.of());
        when(jobTimelineRepository.findByJobPostIdOrderByUpdatedAtAsc(202L)).thenReturn(List.of());

        WorkerCockpitDto cockpit = workerService.getWorkerCockpit("nadeesha@sevalink.com");
        assertEquals(12L, cockpit.getWorkerId());
        assertEquals("Carpentry", cockpit.getCategoryName());
        assertEquals(3000.0, cockpit.getTodayEarnings());
        assertEquals(7, cockpit.getWeeklyEarnings().size());
        assertEquals(3000.0, cockpit.getWeeklyEarnings().get(6));
        assertEquals(2000.0, cockpit.getWeeklyEarnings().get(4));
        assertEquals(203L, cockpit.getActiveJobId());
        assertEquals("Door hinge repair", cockpit.getActiveJobTitle());
        assertEquals("ASSIGNED", cockpit.getActiveJobStatus());
        assertEquals(1750.0, cockpit.getActiveJobAgreedPrice());
    }

    @Test
    void updateWorkerLocationPersistsLocationLabelWhenNonBlank() {
        User user = new User();
        user.setId(40L);
        user.setLocation("Old Location");

        Worker worker = new Worker();
        worker.setId(15L);
        worker.setUser(user);

        when(workerRepository.findById(15L)).thenReturn(Optional.of(worker));
        when(userRepository.save(any(User.class))).thenAnswer(inv -> inv.getArgument(0));
        when(workerRepository.save(any(Worker.class))).thenAnswer(inv -> inv.getArgument(0));

        Worker updated = workerService.updateWorkerLocation(15L, 6.91, 79.86, "Bambalapitiya, Colombo");
        assertEquals(6.91, updated.getLatitude());
        assertEquals(79.86, updated.getLongitude());
        assertEquals("Bambalapitiya, Colombo", updated.getUser().getLocation());
    }
}
