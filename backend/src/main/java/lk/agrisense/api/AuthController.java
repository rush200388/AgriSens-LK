package lk.agrisense.api;

import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/auth")
public class AuthController {
    private final AuthService auth;
    public AuthController(AuthService auth) { this.auth=auth; }
    public record RegisterRequest(String username,String name,String password) {}
    public record LoginRequest(String username,String password) {}

    @PostMapping("/register")
    @ResponseStatus(HttpStatus.CREATED)
    public Map<String,Object> register(@RequestBody RegisterRequest request) {
        return auth.register(request.username(),request.name(),request.password());
    }
    @PostMapping("/login")
    public Map<String,Object> login(@RequestBody LoginRequest request) {
        return auth.login(request.username(),request.password());
    }
    @PostMapping("/logout")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void logout(@RequestHeader(value="Authorization",required=false) String header) {
        auth.logout(header);
    }
}
