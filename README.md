# Paint Quantity Estimator

A Flutter app for estimating wall paint and organizing saved calculations by
room. Calculation history is stored locally on the device.

## Run locally

```sh
flutter pub get
flutter run
```

Run the widget tests with `flutter test`.

## Estimate formula

Paint quantity in liters = wall width × wall height × number of coats ÷ 10.
The estimate assumes coverage of 10 m² per liter per coat.
