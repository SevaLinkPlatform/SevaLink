package com.sevalink.sevalinkbackend.service;

import com.sevalink.sevalinkbackend.dto.AdminWorkerDto;
import com.sevalink.sevalinkbackend.dto.UpdateWorkerProfileRequest;
import com.sevalink.sevalinkbackend.dto.WorkerCockpitDto;
import com.sevalink.sevalinkbackend.model.Category;
import com.sevalink.sevalinkbackend.model.JobPost;
import com.sevalink.sevalinkbackend.model.JobTimeline;
import com.sevalink.sevalinkbackend.model.Quotation;
import com.sevalink.sevalinkbackend.model.Worker;
import com.sevalink.sevalinkbackend.model.WorkerStatus;
import com.sevalink.sevalinkbackend.repository.CategoryRepository;
import com.sevalink.sevalinkbackend.repository.JobTimelineRepository;
import com.sevalink.sevalinkbackend.repository.QuotationRepository;
import com.sevalink.sevalinkbackend.repository.WorkerRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.servlet.support.ServletUriComponentsBuilder;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Objects;
import java.util.Optional;
import java.util.stream.Collectors;

@Service
public class WorkerService {

    @Autowired
    private WorkerRepository workerRepository;

    @Autowired
    private CategoryRepository categoryRepository;

    @Autowired
    private com.sevalink.sevalinkbackend.repository.UserRepository userRepository;

    @Autowired
    private FileStorageService fileStorageService;

    @Autowired
    private QuotationRepository quotationRepository;

    @Autowired
    private JobTimelineRepository jobTimelineRepository;


    // Get all workers
    public List<Worker> getAllWorkers() {
        // Automatically ensure all WORKER users have a Worker profile
        List<com.sevalink.sevalinkbackend.model.User> allUsers = userRepository.findAll();
        for (com.sevalink.sevalinkbackend.model.User u : allUsers) {
            if (com.sevalink.sevalinkbackend.model.UserRole.WORKER.equals(u.getRole())) {
                boolean exists = workerRepository.findByUserId(u.getId()).isPresent();
                if (!exists) {
                    Worker newWorker = new Worker();
                    newWorker.setUser(u);
                    newWorker.setIsAvailable(true);
                    newWorker.setRating(5.0);
                    newWorker.setTotalJobs(0);
                    newWorker.setSkills("Electrician,AC Repair,Wiring");
                    newWorker.setStatus(WorkerStatus.PENDING);
                    workerRepository.save(newWorker);
                }
            }
        }
        return workerRepository.findAll();
    }

    public List<AdminWorkerDto> getAllWorkerDtos() {
        return getAllWorkers().stream()
                .map(this::toAdminWorkerDto)
                .collect(Collectors.toList());
    }

    private AdminWorkerDto toAdminWorkerDto(Worker worker) {
        return AdminWorkerDto.builder()
                .id(worker.getId())
                .fullName(worker.getUser() != null ? worker.getUser().getFullName() : "Unknown")
                .email(worker.getUser() != null ? worker.getUser().getEmail() : null)
                .phoneNumber(worker.getUser() != null ? worker.getUser().getPhoneNumber() : null)
                .category(worker.getCategory() != null ? worker.getCategory().getName() : "Uncategorized")
                .skills(worker.getSkills())
                .status(worker.getStatus() != null ? worker.getStatus().name() : WorkerStatus.PENDING.name())
                .rating(worker.getRating())
                .totalJobs(worker.getTotalJobs())
                .hourlyRate(worker.getHourlyRate())
                .isAvailable(worker.getIsAvailable())
                .createdAt(worker.getUser() != null ? worker.getUser().getCreatedAt() : null)
                .nicNumber(worker.getNicNumber())
                .verificationDocumentUrl(worker.getVerificationDocumentUrl())
                .policeReportUrl(worker.getPoliceReportUrl())
                .rejectionReason(worker.getRejectionReason())
                .build();
    }

    @Transactional
    public AdminWorkerDto verifyWorker(Long workerId, String nicNumber, MultipartFile verificationDoc, MultipartFile policeReport) {
        Worker worker = workerRepository.findById(workerId)
                .orElseThrow(() -> new RuntimeException("Worker not found"));

        String verificationDocName = fileStorageService.storeFile(verificationDoc);
        String policeReportName = fileStorageService.storeFile(policeReport);

        String verDownloadUri = ServletUriComponentsBuilder.fromCurrentContextPath()
                .path("/api/public/uploads/")
                .path(verificationDocName)
                .toUriString();

        String prDownloadUri = ServletUriComponentsBuilder.fromCurrentContextPath()
                .path("/api/public/uploads/")
                .path(policeReportName)
                .toUriString();

        worker.setNicNumber(nicNumber);
        worker.setVerificationDocumentUrl(verDownloadUri);
        worker.setPoliceReportUrl(prDownloadUri);
        worker.setStatus(WorkerStatus.VERIFIED);
        worker.setRejectionReason(null); // Clear rejection reason upon successful verification

        return toAdminWorkerDto(workerRepository.save(worker));
    }

    @Transactional
    public AdminWorkerDto rejectWorker(Long workerId, String rejectionReason) {
        Worker worker = workerRepository.findById(workerId)
                .orElseThrow(() -> new RuntimeException("Worker not found"));

        worker.setStatus(WorkerStatus.REJECTED);
        worker.setRejectionReason(rejectionReason);
        worker.setNicNumber(null);
        worker.setVerificationDocumentUrl(null);
        worker.setPoliceReportUrl(null);

        return toAdminWorkerDto(workerRepository.save(worker));
    }

    public AdminWorkerDto updateWorkerStatus(Long workerId, WorkerStatus status) {
        Worker worker = workerRepository.findById(workerId)
                .orElseThrow(() -> new RuntimeException("Worker not found"));
        worker.setStatus(status);
        if (status == WorkerStatus.PENDING) {
            worker.setNicNumber(null);
            worker.setVerificationDocumentUrl(null);
            worker.setPoliceReportUrl(null);
            worker.setRejectionReason(null);
        }
        return toAdminWorkerDto(workerRepository.save(worker));
    }

    // Get worker by ID
    public Optional<Worker> getWorkerById(Long id) {
        return workerRepository.findById(id);
    }

    // Get worker profile of the currently authenticated user (by email)
    public Worker getWorkerByEmail(String email) {
        com.sevalink.sevalinkbackend.model.User user = userRepository.findByEmail(email)
                .orElseThrow(() -> new RuntimeException("User not found"));

        // Auto-create worker profile if it doesn't exist
        return workerRepository.findByUserId(user.getId()).orElseGet(() -> {
            Worker newWorker = new Worker();
            newWorker.setUser(user);
            newWorker.setIsAvailable(true);
            newWorker.setRating(5.0);
            newWorker.setTotalJobs(0);
            newWorker.setStatus(WorkerStatus.PENDING);
            workerRepository.save(newWorker);
            return newWorker;
        });
    }

    // Search workers by keyword (e.g. "plumber", "electrician")
    public List<Worker> searchWorkers(String keyword) {
        return workerRepository.searchWorkers(keyword);
    }

    // Get only available workers
    public List<Worker> getAvailableWorkers() {
        return workerRepository.findByIsAvailableTrueAndStatus(WorkerStatus.VERIFIED);
    }

    // Update worker availability
    public Worker updateAvailability(Long workerId, Boolean status) {
        Worker worker = workerRepository.findById(workerId)
                .orElseThrow(() -> new RuntimeException("Worker not found"));
        worker.setIsAvailable(status);
        return workerRepository.save(worker);
    }

    // Update worker profile
    @Transactional
    public Worker updateWorkerProfile(Long workerId, UpdateWorkerProfileRequest request) {
        Worker worker = workerRepository.findById(workerId)
                .orElseThrow(() -> new RuntimeException("Worker not found"));

        com.sevalink.sevalinkbackend.model.User user = worker.getUser();
        if (user != null) {
            user.setFullName(request.getFullName());
            user.setPhoneNumber(request.getPhoneNumber());
            user.setLocation(request.getLocation());
            userRepository.save(user);
        }

        worker.setBio(request.getBio());
        worker.setSkills(request.getSkills());
        worker.setHourlyRate(request.getHourlyRate());
        if (request.getRateType() != null && !request.getRateType().isBlank()) {
            worker.setRateType(request.getRateType().trim());
        }
        if (request.getExperienceYears() != null) {
            worker.setExperienceYears(request.getExperienceYears());
        }

        if (request.getCategoryId() != null) {
            Category category = categoryRepository.findById(request.getCategoryId())
                    .orElseThrow(() -> new RuntimeException("Category not found"));
            worker.setCategory(category);
        }

        worker.setLatitude(request.getLatitude());
        worker.setLongitude(request.getLongitude());

        return workerRepository.save(worker);
    }

    // Upload profile image
    @Transactional
    public Worker uploadProfileImage(Long workerId, MultipartFile file) {
        Worker worker = workerRepository.findById(workerId)
                .orElseThrow(() -> new RuntimeException("Worker not found"));

        com.sevalink.sevalinkbackend.model.User user = worker.getUser();
        if (user == null) {
            throw new RuntimeException("User not associated with worker");
        }

        String fileName = fileStorageService.storeFile(file);

        // Build the public URL for the image
        String fileDownloadUri = ServletUriComponentsBuilder.fromCurrentContextPath()
                .path("/api/public/uploads/")
                .path(fileName)
                .toUriString();

        user.setProfileImageUrl(fileDownloadUri);
        userRepository.save(user);

        return worker;
    }

    // Update worker's live coordinates
    @Transactional
    public Worker updateWorkerLocation(Long workerId, Double latitude, Double longitude) {
        return updateWorkerLocation(workerId, latitude, longitude, null);
    }

    @Transactional
    public Worker updateWorkerLocation(Long workerId, Double latitude, Double longitude, String location) {
        Worker worker = workerRepository.findById(workerId)
                .orElseThrow(() -> new RuntimeException("Worker not found"));
        worker.setLatitude(latitude);
        worker.setLongitude(longitude);
        if (location != null && !location.isBlank() && worker.getUser() != null) {
            worker.getUser().setLocation(location.trim());
            userRepository.save(worker.getUser());
        }
        return workerRepository.save(worker);
    }

    public WorkerCockpitDto getWorkerCockpit(String email) {
        Worker worker = getWorkerByEmail(email);
        List<Quotation> workerQuotes = quotationRepository.findByWorkerIdOrderByCreatedAtDesc(worker.getId());

        LocalDate today = LocalDate.now();
        LocalDate monthStart = today.withDayOfMonth(1);
        LocalDate weekStart = today.minusDays(6);

        double todayEarnings = 0.0;
        double monthEarnings = 0.0;
        double[] weekBuckets = new double[7];
        int completedCount = 0;

        JobPost activeJob = null;
        Quotation activeQuote = null;

        for (Quotation q : workerQuotes) {
            if (q == null || !"ACCEPTED".equalsIgnoreCase(q.getStatus()) || q.getJobPost() == null) {
                continue;
            }
            JobPost job = q.getJobPost();
            if ("ASSIGNED".equalsIgnoreCase(job.getStatus()) && activeJob == null) {
                activeJob = job;
                activeQuote = q;
            } else if ("COMPLETED".equalsIgnoreCase(job.getStatus())) {
                completedCount++;
                double earned = q.getProposedPrice() != null
                        ? q.getProposedPrice()
                        : (job.getBudgetMin() != null ? job.getBudgetMin() : 0.0);

                LocalDateTime earnedAt = null;
                List<JobTimeline> timelines = jobTimelineRepository.findByJobPostIdOrderByUpdatedAtAsc(job.getId());
                if (timelines != null && !timelines.isEmpty()) {
                    earnedAt = timelines.stream()
                            .filter(t -> "PAYMENT_DONE".equalsIgnoreCase(t.getStatus())
                                    || "COMPLETED".equalsIgnoreCase(t.getStatus())
                                    || "JOB_DONE".equalsIgnoreCase(t.getStatus()))
                            .map(JobTimeline::getUpdatedAt)
                            .filter(Objects::nonNull)
                            .reduce((first, second) -> second)
                            .orElse(timelines.get(timelines.size() - 1).getUpdatedAt());
                }
                if (earnedAt == null) {
                    earnedAt = q.getCreatedAt() != null ? q.getCreatedAt() : job.getCreatedAt();
                }

                LocalDate earnedDate = earnedAt != null ? earnedAt.toLocalDate() : today;
                if (earnedDate.equals(today)) {
                    todayEarnings += earned;
                }
                if (!earnedDate.isBefore(monthStart) && !earnedDate.isAfter(today)) {
                    monthEarnings += earned;
                }
                if (!earnedDate.isBefore(weekStart) && !earnedDate.isAfter(today)) {
                    int index = (int) ChronoUnit.DAYS.between(weekStart, earnedDate);
                    if (index >= 0 && index < 7) {
                        weekBuckets[index] += earned;
                    }
                }
            }
        }

        List<Double> weeklyEarnings = new ArrayList<>(7);
        for (double bucket : weekBuckets) {
            weeklyEarnings.add(bucket);
        }

        Long activeJobId = null;
        String activeJobTitle = null;
        String activeJobLocation = null;
        String activeJobStatus = null;
        Double activeJobAgreedPrice = null;

        if (activeJob != null) {
            activeJobId = activeJob.getId();
            activeJobTitle = activeJob.getTitle();
            activeJobLocation = activeJob.getLocationName();
            activeJobAgreedPrice = activeQuote.getProposedPrice() != null
                    ? activeQuote.getProposedPrice()
                    : activeJob.getBudgetMin();

            List<JobTimeline> activeTimelines = jobTimelineRepository.findByJobPostIdOrderByUpdatedAtAsc(activeJob.getId());
            if (activeTimelines != null && !activeTimelines.isEmpty()) {
                activeJobStatus = activeTimelines.get(activeTimelines.size() - 1).getStatus();
            } else {
                activeJobStatus = activeJob.getStatus();
            }
        }

        com.sevalink.sevalinkbackend.model.User user = worker.getUser();
        Category category = worker.getCategory();
        int totalCompleted = (worker.getTotalJobs() != null && worker.getTotalJobs() > 0)
                ? worker.getTotalJobs()
                : completedCount;

        return WorkerCockpitDto.builder()
                .workerId(worker.getId())
                .userId(user != null ? user.getId() : null)
                .fullName(user != null ? user.getFullName() : null)
                .profileImageUrl(user != null ? user.getProfileImageUrl() : null)
                .categoryId(category != null ? category.getId() : null)
                .categoryName(category != null ? category.getName() : null)
                .status(worker.getStatus() != null ? worker.getStatus().name() : "PENDING")
                .rejectionReason(worker.getRejectionReason())
                .isAvailable(worker.getIsAvailable() != null && worker.getIsAvailable())
                .hourlyRate(worker.getHourlyRate())
                .rateType(worker.getRateType() != null && !worker.getRateType().isBlank() ? worker.getRateType() : "PER_HOUR")
                .rating(worker.getRating())
                .totalReviews(worker.getTotalReviews())
                .completedJobs(totalCompleted)
                .location(user != null ? user.getLocation() : null)
                .latitude(worker.getLatitude())
                .longitude(worker.getLongitude())
                .todayEarnings(todayEarnings)
                .monthEarnings(monthEarnings)
                .weeklyEarnings(weeklyEarnings)
                .activeJobId(activeJobId)
                .activeJobTitle(activeJobTitle)
                .activeJobLocation(activeJobLocation)
                .activeJobStatus(activeJobStatus)
                .activeJobAgreedPrice(activeJobAgreedPrice)
                .build();
    }
}