package com.sevalink.sevalinkbackend.dto;

import lombok.Builder;
import lombok.Data;
import java.time.LocalDateTime;
import java.util.List;

@Data
@Builder
public class ClientJobDto {
    private Long id;
    private String title;
    private String description;
    private String categoryName;
    private String locationName;
    private Double budgetMin;
    private Double budgetMax;
    private String urgency;
    private String status;
    private String photos;
    private LocalDateTime createdAt;
    private long quoteCount;
    private Double lowestQuotePrice;
    private List<String> quoteWorkerNames;
    private List<String> quoteWorkerAvatars;
    private Double agreedPrice;
    private Long assignedWorkerId;
    private String assignedWorkerName;
    private String assignedWorkerAvatar;
    private String latestTimelineStatus;
    private LocalDateTime jobStartedAt;
}
