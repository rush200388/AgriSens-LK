# AgriSense LK - Measured evaluation

Collected: 2026-11-27T19:32:25+05:30

## AI performance (held-out source images versus independent field sets)

| Crop | Test set | Status | N | Raw accuracy | Macro precision | Macro recall | Macro F1 | Weighted F1 | Coverage | Accepted accuracy |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Tomato | held-out | Measured | 1752 | 90.64% | 91.20% | 90.60% | 90.78% | 90.65% | 71.40% | 96.80% |
| Tomato | field | Not available | -- | -- | -- | -- | -- | -- | -- | -- |
| Potato | held-out | Measured | 255 | 96.08% | 96.21% | 95.64% | 95.90% | 96.06% | 70.59% | 98.33% |
| Potato | field | Not available | -- | -- | -- | -- | -- | -- | -- | -- |
| Rice | held-out | Measured | 171 | 80.12% | 75.40% | 74.09% | 72.23% | 78.80% | 19.30% | 90.91% |
| Rice | field | Not available | -- | -- | -- | -- | -- | -- | -- | -- |
| Chilli | held-out | Measured | 123 | 79.67% | 74.07% | 74.36% | 71.23% | 78.78% | 25.20% | 93.55% |
| Chilli | field | Not available | -- | -- | -- | -- | -- | -- | -- | -- |

Accuracy is based on the full raw confusion matrix (rows true, columns predicted). Macro averages use classes with actual test samples. Per-class files include all classes with zero-denominator precision/recall set to zero. Accepted accuracy applies only to accepted predictions; coverage is their fraction of all images. Scores are not calibrated certainty. Held-out images are not independent Sri Lankan field validation. A field metrics file is only as independent and correctly labelled as the photos supplied.

- Tomato / held-out: 1588 of 1752 raw correct; 1251 accepted (1211 correct), 501 deferred/unsupported.
- Potato / held-out: 245 of 255 raw correct; 180 accepted (177 correct), 75 deferred/unsupported.
- Rice / held-out: 137 of 171 raw correct; 33 accepted (30 correct), 138 deferred/unsupported.
- Chilli / held-out: 98 of 123 raw correct; 31 accepted (29 correct), 92 deferred/unsupported.

## Local integration checks

| ID | Check | Outcome |
|---|---|---|
| API01 | Spring Boot and PostgreSQL health | PASS |
| AI01 | Python service loads all four crop models | PASS |
| API02 | Anonymous officer dashboard denied (401) | PASS |
| API03 | Anonymous farmer state denied (401) | PASS |
| API04 | Anonymous detection history denied (401) | PASS |
| AUTH01 | Public registration creates FARMER only | PASS |
| AUTH02 | Incorrect password denied (401) | PASS |
| AUTH03 | Farmer cannot open officer dashboard (403) | PASS |
| AUTH04 | Farmer can read bilingual officer guidance | PASS |
| SYNC01 | Save crop, task and follow-up to database and reload | PASS |
| SYNC02 | Second farmer cannot read first farmer's records | PASS |
| SYNC03 | Stale revision rejected (409) | PASS |
| SYNC04 | Invalid data rejected (400) without overwrite | PASS |
| AUTH05 | Logout revokes token (401) | PASS |
| AUTH06 | Correct password login and saved record persistence | PASS |

These results cover local API/DB/model availability checks only. They do not prove Android UI operation, clinical/agronomic diagnosis, or production security. Complete the manual checklist separately. No fabricated or assumed PASS results.
