import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:agrisense_app/main.dart';
void main(){
  testWidgets('AgriSense starts on login screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs=await SharedPreferences.getInstance();
    await tester.pumpWidget(AgriSense(prefs:prefs,fetchWeatherOnStart:false));
    expect(find.text('AgriSense LK'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });
}
