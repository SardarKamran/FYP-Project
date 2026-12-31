# Worker recommendations

In a service directory, select **Recommended** and tap the match percentage. **Nearest** retains its distance ordering. The match percentage is a ranking score, not a probability or an accuracy measurement.

## Personalization

The app fits a separate ridge regression for the signed-in customer and selected trade. It joins the customer's completed jobs to valid reviews by job ID and worker ID. Training requires at least three rated jobs involving at least two workers still listed for that trade. This is a configurable design choice in lib/preference_model.dart, not a validated optimum.

The features are current years of experience (capped at ten) and the worker's rating from other customers for the same service. Two neutral ratings stabilize this feature for new workers. The target is the customer's own one-to-five-star rating. The model minimizes squared error with an L2 penalty of 2 on the two slopes. The intercept is unpenalized. The fitted prediction has the weight of two observations when combined with the customer's direct feedback for a known worker. The resulting estimate is limited to one through five stars.

Dart fits the coefficients locally from Firestore snapshots. No additional customer data is uploaded. Android uses a TensorFlow Lite fully connected layer for inference, with the three coefficients supplied at runtime. Chrome and clients without a working native runtime evaluate the same dot product in Dart. The model asset contains the graph only. There are no fabricated training records or pretrained worker scores.

With enough history, personal fit contributes up to 15 points and service ratings up to 10. Without enough history, service ratings contribute up to 25. Both modes use the selected service, distance when available, experience, availability and prior hires. A worker's current profile may differ from their profile at the time of a previous hire.

## Reproduce and evaluate

Run `flutter test test/preference_test.dart test/recommendation_test.dart` for deterministic behavior checks using fixtures. To regenerate the Android asset, install tflite==2.18.0, flatbuffers and numpy in a Python environment and run `python tools/build_preference_model.py`. Rebuild Android after regenerating the asset.

For a live demonstration, use a consenting test account with three rated completed jobs across two workers in one service. Select Recommended, then tap a score and check for Personal fit. Compare with an account with no history. To measure quality, hold out later jobs and compare predictions against a baseline using only data available before those jobs. No accuracy improvement is claimed without this evaluation.
