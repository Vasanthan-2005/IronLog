import 'package:integration_test/integration_test.dart';

import '../test/first_start_test.dart' as first_start;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  first_start.main();
}
