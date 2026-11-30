package lk.agrisense.api;

import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api")
public class OfficerController {
    private final AuthService auth;
    private final JdbcTemplate db;
    public OfficerController(AuthService auth,JdbcTemplate db) {this.auth=auth;this.db=db;}
    private static final String HEADER="Authorization";
    @GetMapping("/officer/dashboard")
    public Map<String,Object> dashboard(@RequestHeader(value=HEADER,required=false) String header) {
        auth.requireOfficer(header);
        return Map.of(
          "farmers",db.queryForObject("SELECT COUNT(*) FROM agri_account WHERE role='FARMER'",Long.class),
          "detections",db.queryForObject("SELECT COUNT(*) FROM detection WHERE account_id IS NOT NULL",Long.class),
          "trends",db.queryForList("SELECT crop,label,COUNT(*) AS count FROM detection WHERE account_id IS NOT NULL GROUP BY crop,label ORDER BY count DESC,crop,label"),
          "recent",db.queryForList("SELECT id,crop,label,confidence,created_at FROM detection WHERE account_id IS NOT NULL ORDER BY created_at DESC,id DESC LIMIT 50"),
          "guidance",guidanceRow());
    }
    private Map<String,Object> guidanceRow() {
        return db.queryForMap("SELECT guidance_en AS en,guidance_si AS si FROM agri_guidance WHERE id=1");
    }
    @GetMapping("/guidance")
    public Map<String,Object> guidance(@RequestHeader(value=HEADER,required=false) String header) {
        auth.requireAccount(header);
        return guidanceRow();
    }
    public record GuidanceRequest(String en,String si) {}
    @PutMapping("/officer/guidance")
    public Map<String,Object> update(@RequestHeader(value=HEADER,required=false) String header,@RequestBody GuidanceRequest request) {
        auth.requireOfficer(header);
        if(request.en()==null || request.si()==null || request.en().isBlank() || request.si().isBlank() || request.en().length()>2000 || request.si().length()>2000)
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Enter both guidance texts (1-2000 characters).");
        db.update("UPDATE agri_guidance SET guidance_en=?,guidance_si=? WHERE id=1",request.en().trim(),request.si().trim());
        return guidanceRow();
    }
}
