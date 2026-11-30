# Chilli Model Evaluation Analysis

## Evaluation Summary

The Chilli disease classification model was evaluated using 123 held-out source-image samples.

| Metric | Result |
|---|---:|
| Total test samples | 123 |
| Raw accuracy | 79.67% |
| Confidence coverage | 25.20% |
| Accepted accuracy | 93.55% |

## Confusion Matrix Analysis

| Actual Class | Cercospora | Healthy | Mite/Thrips | Nutrient Deficiency | Powdery Mildew | Other |
|---|---:|---:|---:|---:|---:|---:|
| Cercospora leaf spot | 18 | 0 | 2 | 3 | 0 | 0 |
| Healthy | 1 | 9 | 0 | 0 | 0 | 0 |
| Mite or thrips damage | 0 | 8 | 5 | 1 | 2 | 0 |
| Possible nutrient deficiency | 4 | 4 | 0 | 7 | 0 | 0 |
| Powdery mildew | 0 | 0 | 0 | 0 | 15 | 0 |
| Other or unsupported | 0 | 0 | 0 | 0 | 0 | 44 |

## Observations

- Cercospora leaf spot: 18 out of 23 correctly classified.
- Healthy: 9 out of 10 correctly classified.
- Mite or thrips damage: 5 out of 16 correctly classified.
- Possible nutrient deficiency: 7 out of 15 correctly classified.
- Powdery mildew: 15 out of 15 correctly classified.
- Other or unsupported: 44 out of 44 correctly classified.
- Mite or thrips damage was frequently confused with Healthy.

## Limitation

These results represent held-out source-image evaluation. They do not establish independent validation using real Sri Lankan field photographs.
