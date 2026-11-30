# Rice Model Evaluation Analysis

## Evaluation Summary

The Rice disease classification model was evaluated using 171 held-out source-image samples.

| Metric | Result |
|---|---:|
| Total test samples | 171 |
| Raw accuracy | 80.12% |
| Confidence coverage | 19.30% |
| Accepted accuracy | 90.91% |

## Confusion Matrix Analysis

| Actual Class | Bacterial blight | Brown spot | Healthy | Leaf blast | Leaf scald | Narrow brown spot | Other |
|---|---:|---:|---:|---:|---:|---:|---:|
| Bacterial leaf blight | 4 | 1 | 6 | 0 | 1 | 5 | 0 |
| Brown spot | 1 | 21 | 0 | 2 | 1 | 2 | 0 |
| Healthy | 0 | 0 | 15 | 0 | 0 | 0 | 0 |
| Leaf blast | 0 | 8 | 0 | 12 | 0 | 0 | 0 |
| Leaf scald | 0 | 1 | 0 | 0 | 12 | 3 | 0 |
| Narrow brown spot | 1 | 1 | 0 | 0 | 1 | 14 | 0 |
| Other or unsupported | 0 | 0 | 0 | 0 | 0 | 0 | 59 |

## Observations

- Bacterial leaf blight: 4 out of 17 correctly classified.
- Brown spot: 21 out of 27 correctly classified.
- Healthy: 15 out of 15 correctly classified.
- Leaf blast: 12 out of 20 correctly classified.
- Leaf scald: 12 out of 16 correctly classified.
- Narrow brown spot: 14 out of 17 correctly classified.
- Other or unsupported: 59 out of 59 correctly classified.
- Bacterial leaf blight was frequently confused with Healthy and Narrow brown spot.

## Limitation

These results represent held-out source-image evaluation. They do not establish independent validation using real Sri Lankan field photographs.
