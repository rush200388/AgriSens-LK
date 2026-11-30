package lk.agrisense.api;

import java.util.List;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/api")
public class DetectionController {
    private final JdbcTemplate db;
    private final RestClient ai;
    private final AuthService auth;
    public DetectionController(JdbcTemplate db, AuthService auth, @Value("${agrisense.ai-url}") String aiUrl) {
        this.db=db; this.auth=auth; this.ai=RestClient.builder().baseUrl(aiUrl).build();
    }

    @GetMapping("/health")
    public Map<String,Object> health(){return Map.of("status","ok","database",db.queryForObject("SELECT current_database()",String.class));}

    @PostMapping(value="/detections/predict", consumes=MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<?> predict(@RequestHeader(value="Authorization",required=false) String header,@RequestParam String crop,@RequestParam MultipartFile image) {
        var account=auth.requireAccount(header);
        if (!"FARMER".equals(account.role())) return ResponseEntity.status(403).body(Map.of("error","Farmer access required"));
        if (!List.of("Tomato","Potato","Rice","Chilli").contains(crop)) return ResponseEntity.badRequest().body(Map.of("error","Unsupported crop"));
        if (image.isEmpty() || image.getSize()>10_000_000) return ResponseEntity.badRequest().body(Map.of("error","Choose a valid image under 10 MB"));
        try{
            var parts=new LinkedMultiValueMap<String,Object>();
            parts.add("crop",crop);
            parts.add("image",new ByteArrayResource(image.getBytes()){
                @Override public String getFilename(){return "leaf.jpg";}
            });
            Map<?,?> prediction=ai.post().uri("/predict").contentType(MediaType.MULTIPART_FORM_DATA).body(parts).retrieve().body(Map.class);
            if(prediction==null|| !(prediction.get("label") instanceof String label) || !(prediction.get("confidence") instanceof Number confidence)) throw new IllegalStateException("Invalid model response");
            // A legacy Tomato-only service must never supply a prediction for another crop.
            Object predictedCrop=prediction.get("crop");
            if(!crop.equals(predictedCrop) && !("Tomato".equals(crop) && predictedCrop==null)) {
                return ResponseEntity.status(503).body(Map.of("error","Start the multi-crop AI server; the selected crop model is unavailable."));
            }
            double confidenceValue=confidence.doubleValue();
            if(!Double.isFinite(confidenceValue)||confidenceValue<0||confidenceValue>1)throw new IllegalStateException("Invalid confidence");
            db.update("INSERT INTO detection(crop,label,confidence,account_id) VALUES (?,?,?,?)",crop,label,confidenceValue,account.id());
            return ResponseEntity.ok(Map.of("crop",crop,"label",label,"confidence",confidenceValue));
         }catch(RestClientResponseException ex){
            if(ex.getStatusCode().value()==400)return ResponseEntity.badRequest().body(Map.of("error","Invalid crop or image. Choose a clear leaf image."));
            if(ex.getStatusCode().value()==503)return ResponseEntity.status(503).body(Map.of("error",crop+" model is not available. Train it and restart the multi-crop AI service."));
            return ResponseEntity.status(503).body(Map.of("error","AI prediction unavailable. Check the Python server."));
        }catch(Exception ex){return ResponseEntity.status(503).body(Map.of("error","Prediction unavailable; check the local model service and database."));}
    }
    @GetMapping("/detections")
    public List<Map<String,Object>> records(@RequestHeader(value="Authorization",required=false) String header){
        var account=auth.requireAccount(header);
        return db.queryForList("SELECT id,crop,label,confidence,created_at FROM detection WHERE account_id=? ORDER BY created_at DESC LIMIT 100",account.id());
    }
}
