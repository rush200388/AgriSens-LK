# Tomato Model Evaluation Analysis

## Evaluation Summary

The Tomato disease classification model was evaluated using 1,752 held-out source-image samples.

| Metric | Result |
|---|---:|
| Total test samples | 1,752 |
| Raw accuracy | 90.64% |
| Confidence coverage | 71.40% |
| Accepted accuracy | 96.80% |

## Confusion Matrix Analysis

The confusion matrix contains 11 classes:

1. Bacterial spot
2. Early blight
3. Late blight
4. Leaf mold
5. Septoria leaf spot
6. Spider mite damage
7. Target spot
8. Yellow leaf curl virus
9. Mosaic virus
10. Healthy
11. Other or unsupported

## Observations

- The model achieved 90.64% raw accuracy.
- Accepted predictions achieved 96.80% accuracy.
- Confidence coverage was 71.40%.
- Bacterial spot had 157 correct predictions.
- Early blight had 115 correct predictions.
- Late blight had 153 correct predictions.
- Leaf mold had 131 correct predictions.
- Septoria leaf spot had 154 correct predictions.
- Spider mite damage had 153 correct predictions.
- Target spot had 154 correct predictions.
- Yellow leaf curl virus had 171 correct predictions.
- Mosaic virus had 52 correct predictions.
- Healthy had 174 correct predictions.
- Other or unsupported had 174 correct predictions.

## Important Finding

A total of 36 disease samples were classified as Healthy in the confusion matrix. This indicates that further evaluation is needed to reduce false Healthy predictions.

## Limitation

These results represent held-out source-image evaluation. They do not establish independent validation using real Sri Lankan field photographs.
