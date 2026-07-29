package com.sevalink.sevalinkbackend.service;

import com.sevalink.sevalinkbackend.dto.RegisterRequest;
import com.sevalink.sevalinkbackend.model.UserRole;
import com.sevalink.sevalinkbackend.repository.UserRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.crypto.password.PasswordEncoder;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.verifyNoInteractions;

@ExtendWith(MockitoExtension.class)
class AuthServiceTest {

    @Mock
    private UserRepository userRepository;

    @Mock
    private PasswordEncoder passwordEncoder;

    @InjectMocks
    private AuthService authService;

    @Test
    void registerRejectsAdminRoleSelfRegistration() {
        RegisterRequest request = new RegisterRequest();
        request.setFullName("Test Admin");
        request.setEmail("admin@example.com");
        request.setPhoneNumber("+94771234567");
        request.setPassword("SecurePass1!");
        request.setRole(UserRole.ADMIN);

        RuntimeException ex = assertThrows(RuntimeException.class, () -> authService.register(request));
        assertTrue(ex.getMessage().toLowerCase().contains("admin"));
        verifyNoInteractions(userRepository);
    }

    @Test
    void registerRejectsNullRole() {
        RegisterRequest request = new RegisterRequest();
        request.setFullName("No Role");
        request.setEmail("norole@example.com");
        request.setRole(null);

        assertThrows(RuntimeException.class, () -> authService.register(request));
        verifyNoInteractions(userRepository);
    }
}
