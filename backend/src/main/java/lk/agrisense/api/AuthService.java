package lk.agrisense.api;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Base64;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.PBEKeySpec;

import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;

@Service
public class AuthService implements ApplicationRunner {
    private final JdbcTemplate db;
    private final SecureRandom random = new SecureRandom();
    private static final int ROUNDS = 600000;
    public record Account(long id, String username, String name, String role) {}
    private record Credential(Account account, String salt, String hash) {}
    public AuthService(JdbcTemplate db) { this.db = db; }

    private static ResponseStatusException bad(String message) {
        return new ResponseStatusException(HttpStatus.BAD_REQUEST, message);
    }
    private static ResponseStatusException unauthorized() {
        return new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Sign in again or check your credentials.");
    }
    private String normalize(String username) {
        if (username == null) throw bad("Username is required.");
        String value = username.trim().toLowerCase(Locale.ROOT);
        if (!value.matches("[a-z0-9._-]{3,40}")) throw bad("Username must be 3-40 letters, numbers, dots, underscores or hyphens.");
        return value;
    }
    private String randomValue(int size) {
        byte[] bytes = new byte[size]; random.nextBytes(bytes);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }
    private String hash(String password, String salt) {
        var spec = new PBEKeySpec(password.toCharArray(), Base64.getUrlDecoder().decode(salt), ROUNDS, 256);
        try {
            byte[] bytes = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).getEncoded();
            return Base64.getEncoder().encodeToString(bytes);
        } catch (Exception e) {
            throw new IllegalStateException("Password hashing unavailable", e);
        } finally { spec.clearPassword(); }
    }
    private String tokenHash(String token) {
        try {
            return Base64.getEncoder().encodeToString(MessageDigest.getInstance("SHA-256").digest(token.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception e) { throw new IllegalStateException(e); }
    }
    private List<Credential> find(String username) {
        return db.query("SELECT id,username,display_name,role,password_salt,password_hash FROM agri_account WHERE username=?",
            (rs,n) -> new Credential(new Account(rs.getLong("id"),rs.getString("username"),rs.getString("display_name"),rs.getString("role")),rs.getString("password_salt"),rs.getString("password_hash")),username);
    }
    private Account create(String username, String name, String password, String role) {
        String u = normalize(username);
        if (name == null || name.trim().isEmpty() || name.trim().length()>80) throw bad("Display name must be 1-80 characters.");
        if (password == null || password.length()<12 || password.length()>128) throw bad("Password must be 12-128 characters.");
        String salt = randomValue(16);
        try {
            Long id = db.queryForObject("INSERT INTO agri_account(username,display_name,password_salt,password_hash,role) VALUES (?,?,?,?,?) RETURNING id",
                Long.class,u,name.trim(),salt,hash(password,salt),role);
            return new Account(id,u,name.trim(),role);
        } catch (DuplicateKeyException e) { throw new ResponseStatusException(HttpStatus.CONFLICT,"Username is already taken."); }
    }
    public Map<String,Object> register(String username,String name,String password) {
        return startSession(create(username,name,password,"FARMER"));
    }
    public Map<String,Object> login(String username,String password) {
        if (password==null || password.length()>128 || username==null) throw unauthorized();
        String u;
        try { u=normalize(username); } catch (ResponseStatusException e) { throw unauthorized(); }
        var found=find(u);
        if (found.isEmpty()) {
            hash(password, "AAAAAAAAAAAAAAAAAAAAAA"); // similar work for missing users
            throw unauthorized();
        }
        Credential c=found.get(0);
        if (!MessageDigest.isEqual(c.hash().getBytes(StandardCharsets.US_ASCII),hash(password,c.salt()).getBytes(StandardCharsets.US_ASCII))) throw unauthorized();
        return startSession(c.account());
    }
    private Map<String,Object> startSession(Account account) {
        db.update("DELETE FROM agri_session WHERE expires_at <= CURRENT_TIMESTAMP");
        String token=randomValue(32);
        db.update("INSERT INTO agri_session(token_hash,account_id,expires_at) VALUES (?,?,CURRENT_TIMESTAMP+INTERVAL '12 hours')",tokenHash(token),account.id());
        return Map.of("token",token,"id",account.id(),"username",account.username(),"name",account.name(),"role",account.role());
    }
    private String bearer(String header) {
        if (header==null || !header.startsWith("Bearer ") || !header.substring(7).matches("[A-Za-z0-9_-]{43}")) throw unauthorized();
        return header.substring(7);
    }
    public Account requireAccount(String header) {
        String token=bearer(header);
        List<Account> accounts=db.query("SELECT a.id,a.username,a.display_name,a.role FROM agri_session s JOIN agri_account a ON a.id=s.account_id WHERE s.token_hash=? AND s.expires_at>CURRENT_TIMESTAMP",
            (rs,n)->new Account(rs.getLong("id"),rs.getString("username"),rs.getString("display_name"),rs.getString("role")),tokenHash(token));
        if(accounts.isEmpty()) throw unauthorized();
        return accounts.get(0);
    }
    public Account requireOfficer(String header) {
        Account a=requireAccount(header);
        if (!"OFFICER".equals(a.role())) throw new ResponseStatusException(HttpStatus.FORBIDDEN,"Officer access required.");
        return a;
    }
    public void logout(String header) {
        db.update("DELETE FROM agri_session WHERE token_hash=?",tokenHash(bearer(header)));
    }
    // Provision a separate test officer only from the local server environment.
    // Neither the public registration endpoint nor a client role field can create officers.
    @Override public void run(ApplicationArguments args) {
        String user=System.getenv("AGRISENSE_OFFICER_USERNAME");
        String pass=System.getenv("AGRISENSE_OFFICER_PASSWORD");
        if ((user==null || user.isBlank()) && (pass==null || pass.isBlank())) return;
        if (user==null || user.isBlank() || pass==null || pass.isBlank()) throw new IllegalStateException("Set both officer environment variables or neither.");
        var existing=find(normalize(user));
        if (!existing.isEmpty()) {
            if (!"OFFICER".equals(existing.get(0).account().role())) throw new IllegalStateException("Officer username already belongs to a farmer; choose another username.");
            System.out.println("Officer account already exists; password was not changed.");
            return;
        }
        create(user,"Agriculture Officer",pass,"OFFICER");
        System.out.println("Local officer account created.");
    }
}
