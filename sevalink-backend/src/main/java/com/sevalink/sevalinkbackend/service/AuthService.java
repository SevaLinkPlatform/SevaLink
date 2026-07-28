package com.sevalink.sevalinkbackend.service;

import com.sevalink.sevalinkbackend.dto.*;
import com.sevalink.sevalinkbackend.model.User;
import com.sevalink.sevalinkbackend.model.UserRole;
import com.sevalink.sevalinkbackend.repository.UserRepository;
import com.sevalink.sevalinkbackend.security.JwtTokenProvider;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.LocalDateTime;
import java.util.UUID;
import com.sevalink.sevalinkbackend.dto.UpdateProfileRequest;

@Service
public class AuthService {

    private static final Logger logger = LoggerFactory.getLogger(AuthService.class);

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private PasswordEncoder passwordEncoder; // BCrypt

    @Autowired
    private JwtTokenProvider jwtTokenProvider;

    @Autowired
    private EmailService emailService;

    /**
     * REGISTER - Create new user account
     * Flow: Validate → Create User → Hash Password → Save → Generate Tokens
     */
    @Transactional
    public AuthResponse register(RegisterRequest request) {

        // STEP 0: Prevent public ADMIN self-registration
        if (request.getRole() == null || UserRole.ADMIN.equals(request.getRole())) {
            throw new RuntimeException("Admin accounts cannot be self-registered");
        }

        // STEP 1: Validate email doesn't exist
        if (userRepository.existsByEmail(request.getEmail())) {
            throw new RuntimeException("Email already registered");
        }

        // STEP 2: Validate phone doesn't exist
        if (userRepository.existsByPhoneNumber(request.getPhoneNumber())) {
            throw new RuntimeException("Phone number already registered");
        }

        // STEP 3: Create new User entity from RegisterRequest
        User user = new User();
        user.setFullName(request.getFullName());
        user.setEmail(request.getEmail());
        user.setPhoneNumber(request.getPhoneNumber());
        user.setBirthday(request.getBirthday());
        user.setRole(request.getRole()); // CLIENT or WORKER from role selection

        // STEP 4: Hash the password (NEVER store plain text!)
        String hashedPassword = passwordEncoder.encode(request.getPassword());
        user.setPasswordHash(hashedPassword);

        // STEP 5: Set default values
        user.setIsPhoneVerified(false); // Will verify via SMS later
        user.setIsActive(true);
        user.setCreatedAt(LocalDateTime.now());
        user.setUpdatedAt(LocalDateTime.now());

        // STEP 6: Save to database
        User savedUser = userRepository.save(user);

        // STEP 7: Generate JWT tokens
        String accessToken = jwtTokenProvider.generateAccessToken(
                savedUser.getEmail(),
                savedUser.getRole());
        String refreshToken = jwtTokenProvider.generateRefreshToken(savedUser.getEmail());

        // STEP 8: Convert User entity to UserDTO (hides password hash)
        UserDTO userDTO = convertToDTO(savedUser);

        // Send email to admin if a WORKER registers and alert is enabled
        try {
            if (UserRole.WORKER.equals(savedUser.getRole())) {
                java.util.List<User> admins = userRepository.findAllByRole(UserRole.ADMIN);
                for (User admin : admins) {
                    if (admin.getWorkerRegistrationAlerts() != null && admin.getWorkerRegistrationAlerts()) {
                        String subject = "SevaLink Admin - New Worker Registered";
                        String body = String.format(
                            "Hello %s,\n\n" +
                            "A new worker has registered on the SevaLink platform.\n\n" +
                            "Worker Details:\n" +
                            "Name: %s\n" +
                            "Email: %s\n" +
                            "Phone: %s\n\n" +
                            "Please login to the Admin Dashboard to manage user verifications.\n\n" +
                            "Best regards,\nSevaLink System",
                            admin.getFullName(),
                            savedUser.getFullName(),
                            savedUser.getEmail(),
                            savedUser.getPhoneNumber()
                        );
                        emailService.sendEmail(admin.getEmail(), subject, body);
                    }
                }
            }
        } catch (Exception e) {
            System.err.println("Failed to send worker registration email alert: " + e.getMessage());
        }

        // STEP 9: Return AuthResponse with tokens + user info
        return new AuthResponse(accessToken, refreshToken, userDTO);
    }

    /**
     * LOGIN - Authenticate existing user
     * Flow: Authenticate → Load User → Generate Tokens → Return
     */
    public AuthResponse login(LoginRequest request) {

        // STEP 1: Find user by email OR phone
        User user = userRepository.findByEmailOrPhoneNumber(request.getIdentifier())
                .orElseThrow(() -> new RuntimeException("Invalid credentials"));

        // STEP 2: Verify password using BCrypt
        // passwordEncoder.matches(plainText, hashedFromDatabase)
        if (!passwordEncoder.matches(request.getPassword(), user.getPasswordHash())) {
            throw new RuntimeException("Invalid credentials");
        }

        // STEP 3: Check if account is active
        if (!user.getIsActive()) {
            throw new RuntimeException("Account deactivated. Contact support.");
        }

        // STEP 4: Update last login time
        user.setLastLogin(LocalDateTime.now());
        userRepository.save(user);

        // STEP 5: Generate JWT tokens
        String accessToken = jwtTokenProvider.generateAccessToken(
                user.getEmail(),
                user.getRole());
        String refreshToken = jwtTokenProvider.generateRefreshToken(user.getEmail());

        // STEP 6: Convert to DTO and return
        UserDTO userDTO = convertToDTO(user);
        return new AuthResponse(accessToken, refreshToken, userDTO);
    }

    /**
     * FORGOT PASSWORD - Send reset link to email
     * Flow: Find user †’ Generate random token †’ Save token †’ Send email
     */
    @Transactional
    public void forgotPassword(ForgotPasswordRequest request) {
        User user = userRepository.findByEmail(request.getEmail())
                .orElseThrow(() -> new RuntimeException("User not found with this email"));

        // Check 1 minute wait time
        if (user.getResetPasswordLastSentAt() != null &&
                user.getResetPasswordLastSentAt().plusMinutes(1).isAfter(LocalDateTime.now())) {
            throw new RuntimeException("Please wait 1 minute before requesting another PIN");
        }

        // Generate 6-digit PIN
        String resetToken = String.format("%06d", new java.util.Random().nextInt(1000000));

        // Save token with expiry (5 minutes from now)
        user.setResetPasswordToken(resetToken);
        user.setResetPasswordTokenExpiry(LocalDateTime.now().plusMinutes(5));
        user.setResetPasswordLastSentAt(LocalDateTime.now());
        userRepository.save(user);

        // Send email with reset link
        boolean emailSent = emailService.sendPasswordResetEmail(user.getEmail(), resetToken);
        if (!emailSent) {
            logger.warn("Password reset PIN was generated successfully but email delivery failed. PIN logged in server output.");
        }
    }

    /**
     * RESET PASSWORD - Actually change the password
     * Flow: Validate token → Update password → Clear reset token
     */
    @Transactional
    public void resetPassword(ResetPasswordRequest request) {
        // Find user by reset token
        User user = userRepository.findByResetPasswordToken(request.getToken())
                .orElseThrow(() -> new RuntimeException("Invalid or expired reset token"));

        // Check if token expired
        if (user.getResetPasswordTokenExpiry().isBefore(LocalDateTime.now())) {
            throw new RuntimeException("Reset token has expired. Request a new one.");
        }

        // Update password (hash it first!)
        user.setPasswordHash(passwordEncoder.encode(request.getNewPassword()));

        // Clear reset token (can't be used again)
        user.setResetPasswordToken(null);
        user.setResetPasswordTokenExpiry(null);

        userRepository.save(user);
    }

    /**
     * REFRESH TOKEN - Get new access token using refresh token
     * Flow: Validate refresh token → Generate new access token
     */
    public AuthResponse refreshToken(String refreshToken) {
        // Validate refresh token
        if (!jwtTokenProvider.validateToken(refreshToken)) {
            throw new RuntimeException("Invalid refresh token");
        }

        // Extract email from refresh token
        String email = jwtTokenProvider.getEmailFromToken(refreshToken);

        // Find user
        User user = userRepository.findByEmail(email)
                .orElseThrow(() -> new RuntimeException("User not found"));

        // Generate NEW access token
        String newAccessToken = jwtTokenProvider.generateAccessToken(
                user.getEmail(),
                user.getRole());

        // Generate NEW refresh token (rotation)
        String newRefreshToken = jwtTokenProvider.generateRefreshToken(user.getEmail());

        UserDTO userDTO = convertToDTO(user);
        return new AuthResponse(newAccessToken, newRefreshToken, userDTO);
    }

    /**
     * LOGOUT - Invalidate tokens
     * For now, we just tell client to delete tokens
     * In production: Add token to blacklist in Redis
     */
    public void logout(String accessToken) {
        if (!jwtTokenProvider.validateToken(accessToken)) {
            throw new RuntimeException("Invalid access token");
        }
        // TODO: Add token to blacklist
        // This prevents the token from being used even if not expired
        SecurityContextHolder.clearContext();
    }

    /**
     * GET CURRENT USER - Get user info from email (from JWT)
     */
    public UserDTO getCurrentUser(String email) {
        User user = userRepository.findByEmail(email)
                .orElseThrow(() -> new RuntimeException("User not found"));
        return convertToDTO(user);
    }

    /**
     * UPDATE PROFILE - Update current user's profile
     */
    @Transactional
    public UserDTO updateProfile(String email, UpdateProfileRequest request) {
        User user = userRepository.findByEmail(email)
                .orElseThrow(() -> new RuntimeException("User not found"));

        // If email is being changed, ensure it's not taken
        if (request.getEmail() != null && !request.getEmail().equals(user.getEmail())) {
            if (userRepository.existsByEmail(request.getEmail())) {
                throw new RuntimeException("Email already in use");
            }
            user.setEmail(request.getEmail());
        }

        if (request.getFullName() != null) user.setFullName(request.getFullName());
        if (request.getPhoneNumber() != null) user.setPhoneNumber(request.getPhoneNumber());
        if (request.getBirthday() != null) user.setBirthday(request.getBirthday());
        if (request.getLocation() != null) user.setLocation(request.getLocation());
        if (request.getProfileImageUrl() != null) user.setProfileImageUrl(request.getProfileImageUrl());
        if (request.getComplaintAlerts() != null) user.setComplaintAlerts(request.getComplaintAlerts());
        if (request.getWorkerRegistrationAlerts() != null) user.setWorkerRegistrationAlerts(request.getWorkerRegistrationAlerts());

        // Change password if requested
        if (request.getNewPassword() != null && !request.getNewPassword().isBlank()) {
            if (request.getOldPassword() == null || request.getOldPassword().isBlank()) {
                throw new RuntimeException("Current password is required to change password");
            }
            if (!passwordEncoder.matches(request.getOldPassword(), user.getPasswordHash())) {
                throw new RuntimeException("Current password is incorrect");
            }
            user.setPasswordHash(passwordEncoder.encode(request.getNewPassword()));
        }

        user.setUpdatedAt(LocalDateTime.now());
        User saved = userRepository.save(user);
        return convertToDTO(saved);
    }

    /**
     * HELPER METHOD: Convert User entity to UserDTO
     * This is where we hide sensitive data (password hash)
     */
    private UserDTO convertToDTO(User user) {
        UserDTO dto = new UserDTO();
        dto.setId(user.getId());
        dto.setFullName(user.getFullName());
        dto.setEmail(user.getEmail());
        dto.setPhoneNumber(user.getPhoneNumber());
        dto.setRole(user.getRole());
        dto.setBirthday(user.getBirthday());
        dto.setIsPhoneVerified(user.getIsPhoneVerified());
        dto.setIsActive(user.getIsActive());
        dto.setComplaintAlerts(user.getComplaintAlerts());
        dto.setWorkerRegistrationAlerts(user.getWorkerRegistrationAlerts());
        // Notice: passwordHash is NOT copied!
        return dto;
    }
}