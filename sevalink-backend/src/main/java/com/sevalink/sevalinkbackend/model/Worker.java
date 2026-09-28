package com.sevalink.sevalinkbackend.model;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.OneToOne;
import jakarta.persistence.Table;
import lombok.Data;

@Data
@Entity
@Table(name = "workers")
public class Worker {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @OneToOne
    @JoinColumn(name = "user_id")
    private User user;

    @ManyToOne
    @JoinColumn(name = "category_id")
    private Category category;

    private String bio;

    private String skills;

    @Column(name = "hourly_rate")
    private Double hourlyRate;

    @Column(name = "rate_type")
    private String rateType = "PER_HOUR";

    private Double rating = 0.0;

    @Column(name = "total_reviews")
    private Integer totalReviews = 0;

    @Column(name = "total_jobs")
    private Integer totalJobs = 0;

    @Column(name = "experience_years")
    private Integer experienceYears = 0;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private WorkerStatus status = WorkerStatus.PENDING;

    @Column(name = "is_available")
    private Boolean isAvailable = true;

    @Column(name = "nic_number")
    private String nicNumber;

    @Column(name = "verification_document_url")
    private String verificationDocumentUrl;

    @Column(name = "police_report_url")
    private String policeReportUrl;

    @Column(name = "rejection_reason")
    private String rejectionReason;

    private Double latitude;
    private Double longitude;
}