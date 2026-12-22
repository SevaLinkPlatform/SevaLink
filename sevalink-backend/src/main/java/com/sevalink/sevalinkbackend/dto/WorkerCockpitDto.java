package com.sevalink.sevalinkbackend.dto;

import lombok.Builder;
import lombok.Data;

import java.util.List;

@Data
@Builder
public class WorkerCockpitDto {
    private Long workerId;
    private Long userId;
    private String fullName;
    private String profileImageUrl;
    private Long categoryId;
    private String categoryName;
    private String status;
    private String rejectionReason;
    private Boolean isAvailable;
    private Double hourlyRate;
    private String rateType;
    private Double rating;
    private Integer totalReviews;
    private Integer completedJobs;
    private String location;
    private Double latitude;
    private Double longitude;
    private Double todayEarnings;
    private Double monthEarnings;
    private List<Double> weeklyEarnings;
    private Long activeJobId;
    private String activeJobTitle;
    private String activeJobLocation;
    private String activeJobStatus;
    private Double activeJobAgreedPrice;
}
