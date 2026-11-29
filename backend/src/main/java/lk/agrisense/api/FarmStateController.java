package lk.agrisense.api;

import java.util.Map;
import java.util.List;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/farm")
public class FarmStateController {
    private final JdbcTemplate db;
    private final AuthService auth;
    public FarmStateController(JdbcTemplate db, AuthService auth) {
        this.db=db; this.auth=auth;
    }

    private long farmerId(String header) {
        var account=auth.requireAccount(header);
        if (!"FARMER".equals(account.role()))
            throw new ResponseStatusException(HttpStatus.FORBIDDEN,"Farmer access required.");
        return account.id();
    }

    @GetMapping("/state")
    public Map<String,Object> get(@RequestHeader(value="Authorization",required=false) String header) {
        long id=farmerId(header);
        List<Map<String,Object>> rows=db.queryForList(
            "SELECT revision,state_json::text AS state FROM agri_farm_state WHERE account_id=?", id);
        if(rows.isEmpty()) return Map.of("revision",0L,"state","{\"crops\":[],\"tasks\":[],\"records\":[]}");
        return rows.get(0);
    }

    public record SaveRequest(Long revision, String state) {}

    @PutMapping("/state")
    public Map<String,Object> save(@RequestHeader(value="Authorization",required=false) String header,
            @RequestBody SaveRequest request) {
        long id=farmerId(header);
        if(request==null || request.revision()==null || request.revision()<0 ||
                request.revision()==Long.MAX_VALUE || request.state()==null || request.state().length()>500000)
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Invalid farm data or revision.");
        long expected=request.revision();
        final int updated;
        try {
            // The account id is taken only from the authenticated session.
            // Compare-and-swap prevents stale device data from overwriting current records.
            if(expected==0) {
                updated=db.update("INSERT INTO agri_farm_state(account_id,revision,state_json) VALUES (?,1,CAST(? AS jsonb)) ON CONFLICT(account_id) DO NOTHING",
                    id,request.state());
            } else {
                updated=db.update("UPDATE agri_farm_state SET revision=revision+1,state_json=CAST(? AS jsonb),updated_at=CURRENT_TIMESTAMP WHERE account_id=? AND revision=?",
                    request.state(),id,expected);
            }
        } catch(DataIntegrityViolationException e) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Invalid farm data. Check record sizes.");
        }
        if(updated!=1) throw new ResponseStatusException(HttpStatus.CONFLICT,"A newer database version exists.");
        return Map.of("revision",expected+1);
    }
}
