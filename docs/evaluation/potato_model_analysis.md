# Potato Model Evaluation Analysis

## Evaluation Summary

- Total test samples: 255
- Raw accuracy: 96.08%
- Confidence coverage: 70.59%
- Accepted accuracy: 98.33%

## Confusion Matrix Analysis

| Actual Class | Early blight | Late blight | Healthy | Other |
|---|---:|---:|---:|---:|
| Early blight | 86 | 2 | 0 | 0 |
| Late blight | 4 | 82 | 1 | 1 |
| Healthy | 1 | 1 | 22 | 0 |
| Other or unsupported | 0 | 0 | 0 | 55 |

## Observations

- Early blight: 86 out of 88 correctly classified.
- Late blight: 82 out of 88 correctly classified.
- Healthy: 22 out of 24 correctly classified.
- Other or unsupported: 55 out of 55 correctly classified.
- Some confusion occurred between Early blight and Late blight.

## Limitation

These are held-out source-image evaluation results, not independent validation using real Sri Lankan field photographs.
